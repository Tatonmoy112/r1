# Design System

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [components-reference-analysis](../02-analysis/components-reference-analysis.md), [app-and-screen-inventory](app-and-screen-inventory.md), [ADR-014](../11-adr/ADR-014-design-system.md), [non-functional](../04-requirements/non-functional.md) (NFR-A11Y-001, NFR-L10N-001, NFR-USAB-001), [FR-CFG](../04-requirements/functional/FR-CFG.md) (FR-CFG-011)

**[Confirmed]** The visual style of `components-reference/` is the **only visual standard** for this product. The user stated: "we will use components style only, nothing else". All apps (admin, ops, kiosk, storefront) share its tokens, colour language, radius, shadows, icon set and component anatomy. New restaurant-specific components are designed **in the same style**. No other UI kit's look (Material, Ant, Bootstrap, vendor screenshots) is introduced. **[Proposed]** Headless accessibility primitives may be used *under* our styling, see [tech-stack](../08-tech-stack/tech-stack.md).

## 1. Principles **[Proposed]**

| # | Principle | Meaning |
|---|---|---|
| 1 | One visual language, several densities | Same tokens everywhere; spacing and type scale change with the *density mode*, not the brand |
| 2 | Speed over decoration on staff screens | POS/waiter/KDS minimise taps, avoid modal chains, keep primary actions in a fixed position |
| 3 | Status is always visible | Order/item/payment/sync state shown with colour **and** text/icon (never colour alone) |
| 4 | Bilingual by default | Every string is translatable; layouts tolerate Bangla text that is about 20–30% longer **[Assumption R-108]** |
| 5 | Offline-honest | Staff always see whether they are online, on LAN-only or offline, and what is still unsynced |
| 6 | Tenant-themable, not tenant-forkable | Tenants change brand colours and logo through tokens; components never change per tenant |

## 2. Tokens

### 2.1 Colour tokens (from the reference, `globals.css`)

| Token | Value | Role |
|---|---|---|
| `--background` | `#ffffff` | Page/card background |
| `--foreground` | `#13162a` | Primary text (17.9:1 on white) |
| `--surface` | `#f9fafb` | App canvas |
| `--muted` | `#f3f4f6` | Hover/inactive fills |
| `--border-soft` | `#e5e7eb` | Neutral borders |
| `--primary` / `--theme-primary` | `#486AB8` | Brand primary. White text on it: **5.21:1 ✓ AA** |
| `--primary-foreground` | `#ffffff` | Text on primary |
| `--brand-orange` | `#F5A623` | Accent |
| `--brand-cyan` | `#00b4d8` | Accent |
| `--theme-border` | `#e0f2f1` | Table/input borders |
| `--theme-header` | `#e0f7fa` | Table header fill (slate-700 text: 9.3:1 ✓) |
| `--theme-action-primary` | `#486AB8` | Edit/submit |
| `--theme-action-danger` | `#ff5252` | Delete |
| `--theme-section-highlight` | `#f59e0b` | Section accent bar, Cancel button |
| `--theme-sidebar-parent-bg` / `-text` | `#486AB8` / `#ffffff` | Active nav |
| `--theme-sidebar-child-text` | `#486AB8` | Active child nav |
| `--theme-pagination-active-bg` / `-text` | `#486AB8` / `#ffffff` | Current page |

Rename `--brand-green` (value `#486AB8`, which is blue) to `--brand-primary`, keeping `brand-green` as a deprecated alias.

### 2.2 Accessibility corrections (contrast measured with WCAG 2.x formula) **[Proposed]**

| Reference usage | Measured | Issue | Correction (keeps the look) |
|---|---|---|---|
| White text on `--theme-action-danger #ff5252` | 3.19:1 | Fails AA for normal text (passes 3:1 for UI component/icon) | Keep for icon-only buttons in admin. Text buttons use `--danger-strong #dc2626` (4.83:1). |
| White text on `--theme-section-highlight #f59e0b` (Cancel button) | 2.15:1 | Fails | Cancel button text becomes `--foreground` on amber (8.32:1), or Cancel becomes a neutral outline button in touch density |
| `text-slate-400 #94a3b8` on white (breadcrumbs, empty-state text) | 2.56:1 | Fails for informative text | Use `slate-500 #64748b` (4.76:1) for any informative text; slate-400 only for decoration |

### 2.3 Semantic status tokens (new) **[Proposed]**

Badges use a tinted background with dark text. All pairs were measured ≥ 4.5:1.

| Token | Text / Background | Ratio | Canonical states mapped |
|---|---|---|---|
| `--status-neutral` | `#475569` / `#f1f5f9` | 6.92 | DRAFT, PENDING, HELD, AVAILABLE, OPEN (session/check), CANCELLED (with strike icon), CLOSED |
| `--status-info` | `#3a5799` / `#eef2fb` | 6.24 | SUBMITTED, ACCEPTED, FIRED, NEW, INITIATED, ACKNOWLEDGED, RESERVED |
| `--status-progress` | `#0e7490` / `#ecfeff` | 5.15 | IN_PROGRESS, PREPARING, OCCUPIED, OUT_FOR_DELIVERY |
| `--status-attention` | `#b45309` / `#fffbeb` | 4.84 | BILL_REQUESTED, PARTIALLY_PAID, PENDING (payment), PENDING_APPROVAL, CLEANING, RECALLED, service request OPEN |
| `--status-success` | `#047857` / `#ecfdf5` | 5.21 | READY, SERVED, COLLECTED, DELIVERED, CAPTURED, PAID, SETTLED, FULFILLED, DONE, RESOLVED, ACTIVE |
| `--status-danger` | `#b91c1c` / `#fef2f2` | 5.91 | REJECTED, VOIDED, FAILED, DELIVERY_FAILED, OUT_OF_SERVICE, SUSPENDED, REVOKED, REFUNDED (reversal) |
| `--status-special` | `#6d28d9` / `#f5f3ff` | 6.48 | PARTIALLY_REFUNDED, offline-created (unsynced) |

Solid variants (white text) for touch buttons and floor tiles: info `#3a5799` (6.99), success `#047857` (5.48), attention `#b45309` (5.02), danger `#dc2626` (4.83).

**KDS dark theme** (high contrast for kitchens, `#0f172a` background): text `#ffffff` (17.85), aging normal `#93c5fd` (9.90), warning `#facc15` (11.66), late `#f87171` (6.45), ready `#4ade80` (10.25). Aging thresholds are configurable (FR-KIT-010).

### 2.4 Typography

| Item | Value | Notes |
|---|---|---|
| Latin family | **Outfit** (reference) | Fix loading: use `var(--font-outfit)` from `next/font` in `--font-sans` (see [analysis §8](../02-analysis/components-reference-analysis.md)) |
| Bengali family | **Hind Siliguri** (recommended) or **Noto Sans Bengali** | Same geometric/humanist feel as Outfit; loaded with the `bengali` subset; stack: `Outfit, "Hind Siliguri", "Noto Sans Bengali", system-ui, sans-serif` **[Proposed, ADR-014]** |
| Mono | Fira Code (reference) | Order numbers, codes |
| Numerals | Tabular figures for prices, quantities and timers (`font-variant-numeric: tabular-nums`) | Columns stay aligned |

Type scale by density:

| Role | Admin (reference) | Touch (POS/waiter/QR) | Kiosk | KDS |
|---|---|---|---|---|
| Body | 13px | 16px | 18px | 18px |
| Small/label | 10–12px | 14px (min) | 16px | 16px |
| Section title | 14px (`text-sm`) | 18px | 22px | 20px |
| Page title | 20px (`text-xl`) | 22px | 28–32px | 22px |
| Price / total | 13–18px | 18–24px bold | 24–32px bold | — |
| Ticket item | — | — | — | 20–24px bold, modifiers 18px |

### 2.5 Spacing, radius, shadow, elevation (from reference classes)

| Token | Reference value | Use |
|---|---|---|
| Radius sm | `rounded-md` (6px) | Inputs, small buttons, row actions |
| Radius md | `rounded-lg` (8px) | Toolbar buttons, icon tiles |
| Radius lg | `rounded-xl` (12px) | Modals, stat cards |
| Radius xl | `rounded-2xl` (16px) | Page sections, tables, toolbars |
| Nav radius | `rounded-[13px]` | Sidebar items |
| Shadow card | `shadow-sm` | Cards, tables |
| Shadow hover | `shadow-md` | Interactive cards |
| Shadow overlay | `shadow-2xl` + backdrop `bg-slate-900/50 backdrop-blur-sm` | Modals, drawers |
| Spacing base | 4px grid (Tailwind) | Admin `p-4`/`p-5`/`gap-4`; touch adds 1.25–1.5× |

### 2.6 Density modes (attribute `data-density` on the app root) **[Proposed]**

| Mode | Apps | Min target size | Base text | Spacing | Notes |
|---|---|---|---|---|---|
| `admin` | admin | 28–32px (reference) | 13px | reference | Mouse/keyboard desktop |
| `touch` | ops (POS, WAITER, EXPO), storefront (QR, online) | **≥ 44px** (QR/online), **≥ 48px** (POS/waiter) | 16px | 1.25× | Gloved/wet hands, glance use |
| `kiosk` | kiosk | ≥ 56px | 18px | 1.5× | Standing distance, accessibility mode (FR-KSK-011) |
| `kds` | ops (KDS, ORDER_DISPLAY) | ≥ 56px bump buttons | 18px | 1.25× | Dark theme default, readable at about 2 m |

### 2.7 Iconography
- **lucide-react** only (reference). Stroke icons with consistent sizes: 14px (admin inline), 16px (admin buttons), 20px (touch), 24–28px (kiosk/KDS).
- Domain icon map (consistent meaning everywhere): table `UtensilsCrossed`, takeaway `ShoppingBag`, delivery `Bike`, QR `QrCode`, kiosk `MonitorSmartphone`, waiter `ConciergeBell`, phone `Phone`, cash `Banknote`, card `CreditCard`, MFS `Smartphone`, offline `WifiOff`, syncing `RefreshCw`, allergen `TriangleAlert`, vegetarian `Leaf`, spicy `Flame`.

## 3. Tenant theming (FR-CFG-011) **[Proposed]**

- The reference `ThemeProvider` mechanism (runtime CSS variables) is kept. The **source of truth moves to tenant/brand configuration** delivered with the app config; `localStorage` is only a cache.
- Tenants may change: `primary` (and derived hover/active tones), `accent`, logo, favicon, and the storefront hero image. They **cannot** change status colours, danger colours or density (safety and consistency).
- Contrast guard: when a tenant chooses a primary colour, the admin UI computes contrast against white. If it is below 4.5:1, it automatically uses dark text on primary or rejects the colour with an explanation.
- Theme applies per **brand** on the storefront, kiosk and receipts, and per **tenant** on admin and ops.

## 4. Component inventory

### 4.1 Reused from components-reference (adapted per [analysis §9](../02-analysis/components-reference-analysis.md))
`DataTable`, `PageToolbar`, `TableActions`, `Pagination`, `FormModal` (+ initialValues and validation), `FormField` (+ number/money/switch/checkbox/multi-select), `FormActions`, `FormSectionHeader`, `SectionHeader`, `ActionModal`, `StatsCard`, `StarRating`, `DashboardShell`, `AdminSidebar`, `AdminTopbar`, `AdminHorizontalNav`, charts styling (recharts).

### 4.2 New primitives (shared, density-aware)
`Button` (primary/secondary/danger/ghost; sizes per density) · `IconButton` (always has `aria-label`) · `Dialog`/`Drawer`/`Sheet` (focus trap, Esc, `aria-modal`) · `ConfirmDialog` (replaces toast-confirm) · `Tooltip` (hover + focus + long-press) · `Badge` / **`StatusBadge`** (canonical state → token + label + icon) · `Tabs` · `SegmentedControl` · `Toast` (react-hot-toast styled) · `Skeleton` · `EmptyState` · `ErrorState` · `Money` (formats minor units in BDT, locale-aware) · `LanguageToggle` (EN/বাংলা).

### 4.3 New restaurant components

| Component | Purpose | Used in | Key behaviour |
|---|---|---|---|
| `ProductCard` | Item tile with image, bilingual name, price, tags (veg, spicy, allergens), sold-out state | QR, kiosk, POS (compact) | Sold-out is disabled with a label (not hidden, configurable); long Bangla names wrap to 2 lines |
| `ModifierSelector` | Modifier groups with min/max/required rules and live price delta | QR, kiosk, POS, waiter | Shows "Choose 1", "Up to 3"; blocks add until rules are met; errors read by screen readers |
| `QuantityStepper` | − / qty / + | All touch | ≥ 48px buttons; long-press repeat |
| `CartPanel` | Lines, modifiers, notes, subtotal/charges/tax/total breakdown | QR, kiosk, POS, online | Server-priced total shown after validation; "price changed" notice (FR-PRC-014); shows the configured "Prices exclude 5% VAT" notice in VAT-exclusive mode (Q-114) |
| `NumPad` | Numeric entry for quantity, cash tendered, discount | POS, waiter | Quick-cash buttons (exact, ৳100, ৳500, ৳1000) |
| `PinPad` | Staff PIN login/switch and manager override | ops | Masked; lockout feedback; never shows the PIN; manager override shows the action being approved |
| `FloorPlan` | Zones and tables, positioned per floor | POS, waiter, admin (editor) | Live table status; pinch/zoom on tablets |
| `TableTile` | One table with number, guests, waiter, elapsed time, status, alerts (service request, bill requested, QR order waiting) | POS, waiter | StatusBadge colours; badge count for pending actions |
| `OrderTicket` | Order summary with rounds, items, statuses | POS, waiter | Grouped by round and course; item-level status chips |
| `KdsTicket` | Station ticket: number/table/token, channel icon, elapsed timer, items with modifiers, notes, seat, course; changes highlighted | KDS, expo | Aging colours; tap item = next state; bump ticket; recall; voids shown struck through in danger colour |
| `PaymentPanel` | Check balance, method buttons, tendered/change, split payments, reference capture (card approval code, MFS TxnID) | POS, waiter | Prevents over-tender errors; shows remaining balance |
| `SplitBillEditor` | Split by item or seat (whole lines move to separate checks); equal-parts and amount splits are offered as split tenders on one check (Q-251) | POS, waiter | Drag/tap whole lines to checks; no fractional quantities in R1; validates totals |
| `TokenDisplay` | Large order tokens for Preparing/Ready | Order display, kiosk confirmation | High contrast; chime on ready (configurable) |
| `ServiceRequestCard` | Guest request with table, type, age | Waiter, POS | Acknowledge/resolve actions |
| `OfflineBanner` / `SyncIndicator` | Online / LAN-only / offline / syncing N items / conflict | All ops screens; kiosk | Persistent, non-dismissible while offline; links to sync detail |
| `ApprovalRequestSheet` | Manager override request (reason, amount, PIN) | ops | Captures reason code (FR-AUD-003); shows "self-approval — will be flagged" when an owner/manager approves their own action (Q-104) |
| `TrainingBanner` | Persistent "TRAINING / প্রশিক্ষণ" marker for branches in training mode (FR-PLT-016) | All ops, kiosk and QR screens; printouts | Non-dismissible; uses `--status-special`; also printed as a header on KOTs and receipts |
| `EscalationBadge` | Wait time and escalation step on a QR round awaiting acceptance (FR-QR-017) | Waiter, POS | Neutral under 2 min, warning at 2 min, danger at 4 min; never colour-only (shows minutes) |
| `VerifyList` | "Payments to verify" rows: method, amount, reference, recorded offline at, verify/dispute (FR-PAY-003/007) | POS, admin | Uses DataTable anatomy; disputed rows link to the conflict case |
| `ShiftCountSheet` | Denomination count for open/close | POS | ৳1–৳1000 denominations; computes expected vs counted |
| `MenuCategoryRail` | Horizontal/vertical category navigation | QR, kiosk, POS | Sticky; scroll-spy on QR |
| `AllergenTag` / `DietTag` | Allergen and dietary labels | All customer channels | Icon + text, not colour only |

## 5. UI states (every data-driven component) **[Proposed]**

| State | Pattern |
|---|---|
| Loading | Skeleton matching the final layout (reference DataTable skeleton); spinner only for actions < 1 s |
| Empty | Reference empty state (icon + message + description) + primary action where relevant |
| Error | Inline error with plain-language message, error code for support, retry action; never show stack traces or server messages verbatim |
| Success | Toast for background success; inline confirmation for checkout/payment (receipt view) |
| Disabled | 50% opacity (reference `disabled:opacity-50`) + tooltip/label explaining **why** (e.g. "Requires manager approval", "Sold out") |
| Offline | `OfflineBanner`; actions not allowed offline are disabled with a reason (e.g. online payment); offline-created records show the `--status-special` marker until synced |
| Syncing | `SyncIndicator` with pending count; no blocking of the user |
| Conflict | Record flagged; manager sees it in the review queue (FR-SYN-009) |
| Stale data | "Updated X ago" on dashboards and floor views after reconnection until a refresh completes |

## 6. Accessibility rules (NFR-A11Y-001) **[Proposed]**

1. Customer-facing UIs (QR, online, kiosk) target **WCAG 2.2 AA**. Staff UIs follow the same rules where practical.
2. Contrast: text ≥ 4.5:1 (≥ 3:1 for ≥ 18.66px bold / 24px), UI components and focus indicators ≥ 3:1.
3. Touch targets: ≥ 44×44px on customer screens, ≥ 48px on POS/waiter, with ≥ 8px spacing between targets.
4. Never use colour alone for status: always add a label or icon.
5. All interactive elements are reachable by keyboard (admin, POS with keyboard), have visible focus, and have accessible names (`aria-label` on icon buttons).
6. Dialogs trap focus, close with Esc and return focus to the trigger.
7. Form errors are announced (`aria-live`) and linked to fields.
8. Respect `prefers-reduced-motion` and the OS font scaling; layouts must survive 200% zoom on QR/online.
9. `lang` attribute switches between `en` and `bn`, so screen readers pronounce correctly.
10. Kiosk accessibility mode: content moved to a lower reach zone and larger text (FR-KSK-011).

## 7. Motion **[Proposed]**

| Use | Duration | Notes |
|---|---|---|
| Hover/press feedback | 100–150ms | Reference `transition` + `active:scale-95` |
| Dialog/drawer | 150–200ms fade/slide | Disabled under reduced-motion |
| New KDS ticket / ready token | Brief highlight pulse ≤ 1s + optional sound | No continuous animation (kitchen distraction) |
| Status change | Colour transition 200ms | |

No decorative animation on POS. Speed and stability come first.

## 8. Content and localization rules
- All copy lives in message catalogs (`en`, `bn`); no string concatenation for sentences (use ICU messages with plurals).
- Money via `Money` component only (minor units → formatted BDT, ৳ symbol, whole-taka cash rounding display per FR-PRC-011).
- Bilingual product content: show the guest's language and fall back to the other if missing.
- Receipt and KOT templates support Bangla. Printer capability may require bitmap rendering by the edge agent **(R-106)**.

## 9. Governance
- Tokens and components live in `packages/ui`. A change follows the lifecycle (Plan → … → Verify), with visual regression snapshots per density (stage 5 Test) and an accessibility audit (stage 6 Audit).
- New components must document: purpose, props, states (§5), density behaviour, a11y notes, and a usage example.

## 10. Open items

| ID | Item |
|---|---|
| Q-124 | Confirm the Bengali font choice (Hind Siliguri vs Noto Sans Bengali) with a visual test of real menu text, including conjuncts and mixed EN/BN lines. |
| Q-125 | May tenants pick a dark storefront theme, or light only for R2? |
| R-108 | Bangla strings may be longer and taller (diacritics) than English; tight POS/KDS layouts may truncate. Mitigation: test every touch screen with real Bangla content before UI sign-off. |
