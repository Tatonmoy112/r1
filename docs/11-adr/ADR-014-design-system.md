# ADR-014 — Design system from components-reference + touch density + Bengali font

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [design-system](../09-ui-ux/design-system.md) · [components-reference-analysis](../02-analysis/components-reference-analysis.md) · [app-and-screen-inventory](../09-ui-ux/app-and-screen-inventory.md)

| Field | Value |
|---|---|
| Status | **Accepted** (Baseline v1.0, 2026-12-21, APR-002) (the "use the components-reference style only" constraint is **[Confirmed]** by the user) |
| Date | 2026-12-21 |
| Deciders | Product owner, UI/UX lead, Frontend lead — accepted by the product owner via APR-002; the appointed tech lead re-confirms at Phase 2 kickoff |

## Context
The user requires that the UI use **the components-reference style only, nothing else**. The reference provides:
- Tailwind v4 tokens in `src/app/globals.css`: `--theme-*` variables, primary `#486AB8`, accent `#F5A623`, cyan `#00b4d8`, danger `#ff5252`, Outfit font, a **13px** body base.
- Runtime theming via `src/components/theme-provider.tsx` (CSS variables, currently persisted only in `localStorage`).
- A shared kit in `src/components/shared/`.

It was built for a **desktop admin** (compact density, small 28–32px controls). POS, waiter, KDS, kiosk and QR screens are touch-first, used at arm's length or in a hot kitchen, and must also show **Bengali** text. Outfit has no Bengali glyphs.

## Decision drivers
User constraint · NFR-A11Y-001 · NFR-L10N-001/002 · NFR-USAB-001 · FR-CFG-011 (tenant theming) · FR-KSK-011.

## Considered options
| Option | Pros | Cons |
|---|---|---|
| **A. Extract the reference into `packages/ui`: same tokens and anatomy, add a `touch` density scale, fix accessibility, tenant-driven theme, Bengali font pairing** | Honours the constraint; one visual language for admin and touch apps; white-label ready | Accessibility gaps in the reference must be fixed during extraction |
| B. Use the reference only for admin; a different library (e.g. shadcn/MUI) for touch apps | Faster touch components | Violates "style only, nothing else"; two visual languages |
| C. Copy reference files into each app | Fast | Duplication and drift; no fixes propagate |

## Decision
**A.**

1. **Tokens:** keep every reference token name and value as the default theme (`--theme-primary`, `--theme-border`, `--theme-header`, `--theme-action-primary`, `--theme-action-danger`, `--theme-section-highlight`, sidebar and pagination tokens, `--brand-*`, surfaces). Add **semantic tokens** for the operational states needed by restaurant screens (table states, ticket aging, payment states, offline banner) that derive from the same palette. Values are defined in [design-system](../09-ui-ux/design-system.md).
2. **Densities:**
   - `admin`: reference metrics (13px base, 32px controls).
   - `touch`: ≥ 16px base text and **≥ 48px** primary touch targets (minimum 44px), larger spacing; KDS and kiosk use larger type scales.

   Density is a provider prop, and components read size tokens rather than hardcoding classes.
3. **Components:** re-implement the reference components (DataTable, PageToolbar, FormModal/FormField, TableActions, Pagination, StatsCard, SectionHeader, FormSectionHeader, ActionModal, FormActions) in `packages/ui` with the same look and these fixes:
   - typed props (no `any`)
   - focus trap, `role="dialog"` and `aria-*` on modals
   - keyboard support
   - accessible confirm dialogs instead of toast-based confirmation for destructive or financial actions
   - `TableActions` keeps its documented `<td>` contract

   New touch components (product tile, modifier picker, numpad, floor-plan table, KDS ticket card, order token board, offline banner) are built in the same visual language.
4. **Theming:**
   - The theme comes from **tenant/brand configuration** (FR-CFG-011, [ADR-013](ADR-013-configuration-entitlements.md)), applied as CSS variables at load.
   - `localStorage` is only a cache for offline start.
   - Tenant themes may override brand colors within **contrast guardrails** (WCAG AA check at save time). Semantic state colors (danger, offline, allergen warnings) are **not** overridable.
5. **Typography:** Outfit for Latin plus **Hind Siliguri** or **Noto Sans Bengali** for Bengali in a single font stack, self-hosted (works offline). The final choice comes from a legibility test on POS and KDS hardware [Open Q-360].
6. **Icons, toasts, charts:** lucide-react, react-hot-toast (non-blocking notices only) and recharts, as in the reference.

## Consequences
- **Positive:** consistent brand across seven apps; white-label without forks; accessibility improves over the reference.
- **Negative:** extraction and fixes take time in stage 4; designers must specify two densities.
- **Risks:** tenant colors that break contrast (mitigated by guardrails); Bengali rendering differences across Android WebViews ([Verify] on target devices).

## Verification / fitness functions
- Visual regression (Playwright screenshots) of `packages/ui` stories in both densities and in EN/BN.
- axe-core: zero serious or critical violations on customer-facing screens (NFR-A11Y-001).
- Touch-target lint or story check: interactive elements in `touch` density are ≥ 44×44 px.
- Side-by-side design review of admin screens against components-reference at baseline approval. Any deviation needs a recorded reason.

## Related
[ADR-006](ADR-006-nextjs-frontends-static-pwa.md) · [ADR-013](ADR-013-configuration-entitlements.md) · [design-system](../09-ui-ux/design-system.md)
