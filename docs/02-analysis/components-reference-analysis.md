# components-reference — Existing Codebase Analysis

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [design-system](../09-ui-ux/design-system.md), [demo-plan-review](demo-plan-review.md), [ADR-014](../11-adr/ADR-014-design-system.md), [ADR-012](../11-adr/ADR-012-authentication-devices-pin.md), [ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md)

This analysis follows guideline §3 (Existing Project & Codebase Analysis). `components-reference/` was **read only**; nothing in it was changed. Paths are relative to `components-reference/`.

## 1. Purpose and scope of the reference

| Item | Finding |
|---|---|
| What it is | A Next.js admin/ERP portal shell called "S1 Portal" (`src/app/layout.tsx:14`). Its business modules are HRM, recruitment, training and access control. |
| Role in this project | **[Confirmed]** The user stated it is used **for component style only**. Its business modules (HRM etc.) are not requirements for the restaurant platform. |
| Git | Its own repository, single commit `5c57a60 Initial commit`, clean working tree at the time of analysis |
| Size | 73 source files under `src/`. Five pages are 10-line placeholders (`crm`, `finance`, `hr`, `inventory`, `procurement`). |

## 2. Technology stack and versions (from `package.json`)

| Layer | Package | Version | Notes |
|---|---|---|---|
| Framework | next | 16.2.9 | App Router, route groups. `AGENTS.md` warns that this Next version has breaking changes; read `node_modules/next/dist/docs/` before coding. **[Verify]** |
| UI runtime | react / react-dom | 19.2.4 | |
| Styling | tailwindcss, @tailwindcss/postcss | ^4 | Tailwind v4 CSS-first config (`@theme inline` in `globals.css`). No `tailwind.config.*`. |
| Class utils | clsx ^2.1.1, tailwind-merge ^3.6.0 | | `src/lib/utils/cn.ts` |
| State | @reduxjs/toolkit ^2.12.0, react-redux ^9.3.0 | | Only one slice (`auth`) |
| Icons | lucide-react ^1.18.0 | | Used across all components |
| Toasts | react-hot-toast ^2.6.0 | | Also used as a confirmation dialog (`src/lib/toast-utils.tsx`) |
| Charts | recharts ^3.8.1 | | `src/components/dashboard/charts.tsx` |
| Lint | eslint ^9, eslint-config-next 16.2.9 | | `no-explicit-any` **off**; `exhaustive-deps` downgraded to warn |
| TS | typescript ^5, `strict: true` | | Path alias `@/* → src/*` |

**Missing:**
- No test framework, formatter config (Prettier), CI, Dockerfile or `.env.example`.
- `node_modules` is not installed in the reference copy.

## 3. Folder structure

```
src/
├── app/
│   ├── layout.tsx            Root: Outfit font, ThemeProvider → StoreProvider → Toaster
│   ├── page.tsx              redirect("/dashboard")
│   ├── globals.css           Design tokens (CSS vars + @theme inline)
│   └── (dashboard)/          Route group wrapped by DashboardShell
│       ├── dashboard/        KPI cards + recharts demo (USD, ERP demo data)
│       ├── users|roles|permissions/   Access-control CRUD pages (API + mock fallback)
│       ├── settings/theme/   Runtime theme editor
│       └── hrm/…             HRM demo pages (mock data)
├── components/
│   ├── shared/               ★ Reusable kit (see §5)
│   ├── layout/               DashboardShell, AdminSidebar, AdminTopbar, AdminHorizontalNav
│   ├── access-control/       user/role/permission modals
│   ├── auth/auth-guard.tsx   Client-side route guard (NOT mounted anywhere)
│   ├── dashboard/charts.tsx
│   └── theme-provider.tsx    Runtime CSS-variable theming
├── lib/  api-client.ts · constants/routes.ts (nav + permission map) · toast-utils.tsx · utils/cn.ts
├── services/  authService, userService, roleService, permissionService
├── store/     index.ts, hooks.ts, provider.tsx (session hydration), slices/auth-slice.ts
├── types/     auth.ts, access-control.ts
└── middleware.ts             Only redirects "/" → "/dashboard"
```

## 4. Design tokens (exact values, `src/app/globals.css`)

| Token (CSS var) | Value | Tailwind utility (via `@theme inline`) | Usage |
|---|---|---|---|
| `--background` | `#ffffff` | `bg-background` | Page background |
| `--foreground` | `#13162a` | `text-foreground` | Body text |
| `--primary` | `#486AB8` | `bg-primary`, `text-primary` | Primary actions |
| `--primary-foreground` | `#ffffff` | | Text on primary |
| `--muted` | `#f3f4f6` | `bg-muted` | Hover backgrounds |
| `--border-soft` | `#e5e7eb` | `border-border-soft` | Neutral borders |
| `--table-header` | `#f3f4f5` | `bg-table-header` | Legacy table header |
| `--surface` | `#f9fafb` | `bg-surface` | App canvas, inputs |
| `--brand-green` | `#486AB8` | `brand-green` | **Misnamed**: the value is blue. Used for focus rings and the spinner. |
| `--brand-orange` | `#F5A623` | `brand-orange` | Accent |
| `--brand-cyan` | `#00b4d8` | `brand-cyan` | Accent |
| `--theme-primary` | `#486AB8` | `theme-primary` | Runtime-themable primary |
| `--theme-border` | `#e0f2f1` | `border-theme-border` | Table/input borders |
| `--theme-header` | `#e0f7fa` | `bg-theme-header` | Table header background |
| `--theme-action-primary` | `#486AB8` | `bg-theme-action-primary` | Edit / submit buttons |
| `--theme-action-danger` | `#ff5252` | `bg-theme-action-danger` | Delete buttons |
| `--theme-section-highlight` | `#f59e0b` | `bg-theme-section-highlight` | Section accent bar, Cancel button |
| `--theme-sidebar-parent-bg` / `-text` | `#486AB8` / `#ffffff` | | Active top-level nav |
| `--theme-sidebar-child-text` | `#486AB8` | | Active child nav |
| `--theme-pagination-active-bg` / `-text` | `#486AB8` / `#ffffff` | | Current page |
| Font | `"Outfit", "Inter", "Segoe UI", sans-serif` | `font-sans` | Body **13px** (`globals.css:66`) |
| Mono | `"Fira Code", monospace` | `font-mono` | |

Recurring visual patterns (class level):

| Pattern | Classes |
|---|---|
| Cards/sections | `rounded-2xl border border-slate-100 bg-white p-4 shadow-sm` (PageToolbar, Pagination); DataTable uses `border-theme-border` |
| Stat cards / modals | `rounded-xl` with `shadow-sm` (cards) or `shadow-2xl` (modals) |
| Buttons | `h-8 rounded-lg text-xs font-semibold` (toolbar); `rounded-md px-6 py-2 text-xs font-bold` (form actions); `h-7 w-7 rounded-md` icon actions |
| Inputs | `rounded-md border border-theme-border px-3 py-2 text-xs focus:border-theme-primary focus:ring-2 focus:ring-theme-primary/10` |
| Labels | `text-xs font-bold text-slate-700`, required `*` in `text-red-500` |
| Table head | `bg-theme-header text-[10px] font-bold uppercase tracking-wider text-slate-700` |
| Modal backdrop | `bg-slate-900/50 backdrop-blur-sm`; header `bg-slate-50/50 border-b border-slate-100` |
| Tooltips | `bg-slate-800 text-white text-[10px] rounded-md`, CSS hover-only |
| Section accent | 4–6px left bar in `bg-theme-section-highlight` |

## 5. Shared component inventory (`src/components/shared/`)

| Component | Purpose | Key props | Reuse verdict |
|---|---|---|---|
| `DataTable` | Table wrapper with sticky header, empty state, skeleton loading, row selection | `headers`, `children` (`<tr>`s), `colSpan`, `isEmpty`, `isLoading`, `selectable`, `selectedIds`, `pageIds`, `onSelectionChange` | **Preserve** for admin. Adapt: typed header model (remove `as any`, `data-table.tsx:93-94`), sortable headers, server pagination hooks. |
| `PageToolbar` | Page title, breadcrumbs, search, utility icons (filter/export/reload/print), per-page select, primary action, icon add | `title`, `breadcrumbs`, `searchValue`, `onSearchChange`, `actionLabel`, `onAction`, `onAdd`, `perPage`, `showUtilities` … | **Preserve** for admin. Adapt: hide utility icons that have no handler (today they render with no-op actions), add i18n labels. |
| `TableActions` | Row action buttons (link/view/play/edit/delete) rendered as their own `<td>` | `id`, `onView/onEdit/onDelete…`, `show*`, `confirmMessage` | **Adapt**: rename "Play"; permission-aware visibility; keep the "renders its own `<td>`" rule documented in the reference README. |
| `Pagination` | Page numbers + "Go to" | `currentPage`, `lastPage`, `onPageChange` | **Preserve** (admin). |
| `FormModal` | Config-driven create/edit modal | `fields: FormModalField[]`, `onSubmit`, `gridCols`, `maxWidth`, `children` | **Adapt**: it resets state to `{}` on open (`form-modal.tsx:44`), so **edit mode cannot pre-fill values**. It needs `initialValues`, schema validation (zod), field-level errors, numeric/money/checkbox/switch/multi-select field types, and an async submitting state. |
| `FormField` | Labeled input: text, password, email, date, time, select, radio, file, textarea | `label`, `type`, `options`, `value: string`, `onChange(string)` | **Adapt**: values are string-only. Add number/money (minor units), checkbox, switch, color, and an `error` prop. `helperText` is always rendered red, so it cannot carry plain help text. |
| `FormActions` | Cancel/submit or custom button row | `onCancel`, `submitText`, `customActions` | **Preserve**. Note: Cancel uses the *highlight (amber)* color, so keep that convention or make it explicit in tokens. |
| `FormSectionHeader`, `SectionHeader` | Section headings with a left accent bar (+ optional add button) | `title`, `colorClass`, `onAdd` | **Preserve**. |
| `ActionModal` | Read-only key/value detail modal with action buttons | `title`, `data[]`, `actions[]` | **Preserve**. Add focus trap and Esc to close (shared modal primitive). |
| `StatsCard` | KPI tile with icon | `title`, `value`, `icon`, color classes | **Preserve**. Extend with delta/trend and a loading state. |
| `StarRating`, `CompetencyRatings` | Rating input (HRM appraisal) | `value`, `onChange`, `max` | Reuse `StarRating` for customer feedback (FR-CUS-005, FR-QR-013). Drop `CompetencyRatings` (HRM-specific). |

**Other components:**

| Component | Verdict |
|---|---|
| `components/layout/*` (DashboardShell with left/right/top/bottom nav positions, collapsible sidebar, mobile drawer, recursive nav tree) | **Preserve** for the admin app |
| `access-control/*` modals | Pattern reference only. Rebuild against our permission model ([permissions-matrix](../04-requirements/permissions-matrix.md)). |
| `dashboard/charts.tsx` (recharts) | Reference for chart styling only |

**Accessibility gaps across the kit:**
- Modals have no `role="dialog"`/`aria-modal`, focus trap or Esc handling.
- Tooltips are hover-only, so they are not keyboard or touch accessible.
- Icon buttons in `PageToolbar` utilities have no `aria-label`.
- The DataTable selection checkboxes have no labels.

## 6. Layout, navigation and permission model

- `src/lib/constants/routes.ts` defines `adminNavItems` as a tree with optional `permission` / `requiredRole` per node.
  - `filterNavByPermissions` (`routes.ts:130`) hides nodes the user cannot access.
  - `getRequiredPermissionForPath` (`routes.ts:192`) maps a URL to its required permission.
  - **[Proposed] Adapt:** this is a good pattern for the admin app's menu, *as a UX convenience only*.
- Wildcard rules are hard-coded role-name checks: `"SUPER_ADMIN"` / `"super_admin"` (`routes.ts:135`, `auth-guard.tsx:48`).
  - **Do not carry.** Authorization must come from server-resolved permissions (FR-IAM-005), never from role-name strings.
- `ThemeProvider` (`src/components/theme-provider.tsx`) writes 11 CSS variables at runtime and persists them in `localStorage["erp-theme-colors"]` (lines 49, 93). It also supports `layoutPosition`.
  - **[Proposed] Adapt** for tenant/brand theming (FR-CFG-011): the source becomes server configuration, and localStorage is used only as a cache.

## 7. Data access, auth and session

| Area | Behavior | Assessment |
|---|---|---|
| API base URL | `process.env.NEXT_PUBLIC_API_BASE_URL \|\| "https://trendsbird.org/banglabid/api"` (`src/lib/api-client.ts:3`) | **Do not carry**: hardcoded production fallback. A missing environment variable must fail the build. |
| Response envelope | Unwraps NestJS `{success, data, meta}` | **Preserve** the convention. It matches D2 (NestJS) **[Confirmed D2]**. |
| CSRF | Fetches `GET /auth/csrf`, sends `X-CSRF-Token` on unsafe methods, and retries once on a 403 whose message matches `/csrf\|token/i` (`api-client.ts:175`) | **Adapt**: keep the double-submit pattern for the cookie-session admin app ([ADR-012](../11-adr/ADR-012-authentication-devices-pin.md)). Don't infer CSRF failure from message text; use a specific error code. |
| GET cache | Module-level `Map` keyed by URL only, 15 s TTL (`api-client.ts:31-32`), cleared on any mutation (`:86`) | **Do not carry as-is.** Not scoped to tenant, user or branch: after a user or tenant switch on a shared device, stale data from another identity can be served. Replace with a query cache (e.g. TanStack Query) keyed by tenant + user + params. |
| Retry | Retries 429, timeout (15 s abort, `:141`, `:232`) and CSRF 403, up to `maxRetries = 2` (`:125`), **for every method including POST/PATCH/DELETE** | **Do not carry.** Retrying a non-idempotent POST after a timeout can create **duplicate orders or payments**. All commands must carry an idempotency key ([ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md), FR-ORD-002, NFR-REL-002). |
| Errors | Any network error becomes `ApiError(503, "Could not connect…")` | Adapt: typed error codes, plus a distinction between offline and server down (FR-SYN-002). |
| Session storage | `setSession` writes `portal_session` = JSON of user **including permissions** and `user_role` into **JS-readable cookies** (`src/store/slices/auth-slice.ts:17-23, 66-67`), `SameSite=Lax`, no `Secure` | **Do not carry.** The values can be read and edited in the browser, so they must never be trusted. Use HttpOnly `Secure` session cookies ([ADR-012](../11-adr/ADR-012-authentication-devices-pin.md)). |
| Hydration | `SessionHydrator` skips `/auth/me` if the cookie exists (`store/provider.tsx`) | **Do not carry.** A stale or forged cookie session is accepted without server validation. |
| Route guard | `AuthGuard` checks permissions client-side and redirects to `/login` | It is **never mounted** (no import anywhere), so routes are unguarded. There is also **no `/login` page** in `src/app`. Client guards are UX only; enforcement is server-side (FR-IAM-005). |
| Middleware | `src/middleware.ts` only redirects `/` | The topbar comment says "middleware clears cookies safely" (`admin-topbar.tsx:93`), but it does not. **Do not carry** the assumption. Note: Next 16 may rename or alter middleware conventions **[Verify]**. |
| Mock fallbacks | Users page falls back to `MOCK_USERS` on any failure, **including 401** (`app/(dashboard)/users/page.tsx:82-97`); HRM pages use static mock arrays | **Do not carry.** Silent mock data in a POS could show fake menus or totals. Use explicit fixtures in dev/test only. |
| Logging | 48 `console.*` calls in `src/`, including cache logs per request | Replace with a leveled logger stripped in production builds |
| Types | 47 `any` usages; `no-explicit-any` disabled in ESLint | Re-enable the rule in the new repo ([engineering-standards](../12-project-management/engineering-standards.md)) |
| Currency/locale | Dashboard shows `$` amounts (`dashboard/page.tsx:17`) | Replace with BDT formatting (NFR-L10N-002) |

## 8. UX density and typography

- Admin density is **13px body, 10–11px labels, 28–32px controls** (`h-7`, `h-8`). That is fine for back-office desktop use, but **below touch guidance** for POS, waiter, kiosk, KDS and QR screens. [design-system](../09-ui-ux/design-system.md) defines a *touch* density (16px or larger text, targets of at least 44–48px).
- `layout.tsx:8-11` loads Outfit through `next/font` as CSS variable `--font-outfit`, but `globals.css:35, 64` refers to the literal family `"Outfit"` and never uses `var(--font-outfit)`.
  - `next/font` usually registers a generated family name, so the self-hosted font may not be applied, and pages may fall back to Inter or Segoe UI. **[Assumption R-100]**: verify in a browser during design-system extraction.
- **Outfit has no Bengali glyphs.** Bangla text (D1) would fall back to a system font and render inconsistently. A Bengali-capable pair is required ([ADR-014](../11-adr/ADR-014-design-system.md)).
- Fonts loaded with `subsets: ["latin"]` only.

## 9. Findings summary — Preserve / Adapt / Replace / Do not carry

| # | Item | Verdict | Target |
|---|---|---|---|
| 1 | Color tokens, radius/shadow/spacing conventions, Outfit, lucide icons | **Preserve** | `packages/ui` tokens |
| 2 | Runtime CSS-variable theming (`ThemeProvider`) | **Adapt** | Tenant/brand theme from config (FR-CFG-011) |
| 3 | DataTable, PageToolbar, Pagination, SectionHeader, FormSectionHeader, FormActions, ActionModal, StatsCard, StarRating | **Preserve** (minor fixes) | `packages/ui/admin` |
| 4 | FormModal / FormField | **Adapt** (initial values, schema validation, typed values, more field types) | `packages/ui/forms` |
| 5 | DashboardShell, sidebar, topbar, horizontal nav, nav-permission filtering | **Adapt** (i18n, server-resolved permission set) | `apps/admin` |
| 6 | NestJS response envelope + CSRF double-submit | **Adapt** | `packages/api-client` (generated from OpenAPI) |
| 7 | Toast-based `confirmAction` | **Replace** with an accessible ConfirmDialog (keyboard, focus trap) | `packages/ui` |
| 8 | Redux store for server data | **Replace** with a query cache for server state; keep a small client store for UI/device state ([tech-stack](../08-tech-stack/tech-stack.md)) | — |
| 9 | Hardcoded API fallback URL | **Do not carry** | Env validation at build |
| 10 | JS-readable session/permission cookies; skipped server validation | **Do not carry** | [ADR-012](../11-adr/ADR-012-authentication-devices-pin.md) |
| 11 | Client-only guard (unmounted), no-op middleware, role-string wildcards | **Do not carry** | Server-side authz (FR-IAM-005) |
| 12 | URL-keyed global GET cache | **Do not carry** | Tenant/user-scoped query cache |
| 13 | Automatic retry of non-idempotent requests | **Do not carry** | Idempotency keys ([ADR-008](../11-adr/ADR-008-uuidv7-idempotency.md)) |
| 14 | Mock-data fallbacks on API failure | **Do not carry** | Explicit offline mode (FR-SYN-002) |
| 15 | `console.*` noise, `any` allowed | **Do not carry** | [engineering-standards](../12-project-management/engineering-standards.md) |
| 16 | HRM/recruitment/training pages and types | **Not applicable** (out of domain) | — |

## 10. Recommendation — extraction into `packages/ui` **[Proposed]**

1. **Tokens first.**
   - Port `globals.css` variables into `packages/ui/tokens.css` unchanged.
   - Rename `brand-green` to `brand-primary`, keeping an alias for compatibility.
   - Add semantic status tokens and density tokens ([design-system](../09-ui-ux/design-system.md)).
2. **Two density layers, one visual language.**
   - `data-density="admin"` (reference values) and `data-density="touch"` (larger type, spacing and targets).
   - Same colors, radius scale, shadows and icon set, so POS and kiosk look like the same product as the admin.
3. **Component tiers.**
   - `ui/primitives`: Button, IconButton, Input, Select, Dialog, Tooltip, Badge. Accessible, density-aware.
   - `ui/admin`: the reference kit, adapted.
   - `ui/touch`: new restaurant components, listed in [design-system §7](../09-ui-ux/design-system.md).
4. **Bilingual typography**: Outfit for Latin plus a Bengali family with the `bengali` subset, wired through `var(--font-*)` correctly.
5. **Verification at extraction (stage 5 Test):**
   - Visual comparison of each ported component against the reference.
   - Contrast checks of all token pairs.
   - Keyboard-only walkthrough of every modal.

## 11. Open items from this analysis

| ID | Item |
|---|---|
| R-100 | Outfit may not actually load because of the `next/font` variable mismatch. Verify during extraction (low impact; style fidelity). |
| Q-100 | Should the admin app keep the reference's four nav positions (left/right/top/bottom) as a user preference, or fix it to left only for simplicity? |
