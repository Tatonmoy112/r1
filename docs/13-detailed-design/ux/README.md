# UX — Screen Flows, Wireframes and Prototypes (D-06)

> Status: Draft v0.1 (Wave B, pending APR-008) · Lifecycle stage: 2 — Document (Phase 2) · Related: [app-and-screen-inventory](../../09-ui-ux/app-and-screen-inventory.md), [design-system](../../09-ui-ux/design-system.md), [design-system-package](../design-system-package.md), [api-guide](../api/api-guide.md), [event-catalog](../events/event-catalog.md), [offline-sync-protocol](../sync/offline-sync-protocol.md)

D-06 turns the [screen inventory](../../09-ui-ux/app-and-screen-inventory.md) into reviewable screens. It has three parts:
- [screen-flows](screen-flows.md): navigation per app, drawn in mermaid.
- `wireframes/`: an annotated wireframe for **every R1 screen** (88). R2+ screens appear only as a "not in R1" line.
- [prototypes](../prototypes/index.html): clickable, offline HTML for the five core flows, in the reference visual style (tokens from design-system §2).

Wireframes describe layout, behaviour and contract bindings. They are not pixel designs: the visual language is defined by the design-system tokens and shown in the prototypes.

## Files
| File | Screens |
|---|---|
| [wireframes/plt.md](wireframes/plt.md) | Platform console `SCR-PLT` |
| [wireframes/adm.md](wireframes/adm.md) | Restaurant back office `SCR-ADM` |
| [wireframes/pos.md](wireframes/pos.md) | Ops POS mode `SCR-POS` |
| [wireframes/wtr.md](wireframes/wtr.md) | Ops WAITER mode `SCR-WTR` |
| [wireframes/kds-exp.md](wireframes/kds-exp.md) | Ops KDS and EXPO modes `SCR-KDS`, `SCR-EXP` |
| [wireframes/qr.md](wireframes/qr.md) | Storefront QR `SCR-QR` |
| [wireframes/edg.md](wireframes/edg.md) | Edge-agent local status page `SCR-EDG` |

## Wireframe format (checked by `tools/doc-qa/ux-coverage.mjs`)
Each R1 screen is one level-2 section, in inventory order. Its heading is exactly `## SCR-<APP>-<nnn> — <inventory title>`, followed by these parts in this order:

1. **Summary table**, with these rows:

   | Row | Content |
   |---|---|
   | App · density | e.g. `ops POS · touch` |
   | Roles · permissions | Roles from the inventory; permissions in backticks, from the [permissions matrix](../../04-requirements/permissions-matrix.md) or the pseudo-permissions in [design-conventions §2](../design-conventions.md) |
   | FRs | Every FR from the inventory row, plus any FR the screen also implements |
   | Edge cases | EC IDs the screen handles, or `none` |
   | Entry | How the user arrives |
   | Exits | Where actions lead (other SCR IDs) |

2. **Layout:** a ` ```text ` block with a box-drawing sketch at the target form factor (inventory §1):
   - POS: 15.6" landscape;
   - waiter: 6" portrait phone;
   - KDS: 10–13" landscape tablet;
   - QR: phone portrait;
   - admin: desktop.

   Numbered markers `[1]`, `[2]` … in the sketch point to the element table.

3. **Elements:** a table `| # | Element | Behaviour | Contract |`. The Contract cell names the operationId(s) the element calls (in backticks) and the events that refresh it through realtime (in backticks), or `UI-only`.

4. **States:** a table `| State | Behaviour |` with at least these rows:
   - Loading
   - Empty
   - Error
   - Offline (what works in LAN_ONLY and DEVICE_ONLY, taken from the operation's `x-offline`)
   - No permission (hidden or disabled, and why)

   Add more rows where they apply, for example Conflict, Stale data, Approval needed, Sold out, Training mode.

5. **Notes:** bullets for:
   - Bangla / long text (R-108);
   - accessibility (design-system §6);
   - money and number formatting;
   - anything to confirm, as a CR candidate or an open question.

**Notation**

| Mark | Meaning |
|---|---|
| `[ Button ]` | Button |
| `[■]` / `[ ]` | Checkbox, on / off |
| `( )` / `(•)` | Radio button |
| `▾` | Select |
| `⌕` | Search |
| `⋮` | Overflow menu |
| `◀ ▶` | Navigation |
| `▓` | Image |
| `···` | Repeating rows |
| `৳` | Money: whole taka on screen, minor units on the API |

Status words are canonical enum values (see [design-system §2.3](../../09-ui-ux/design-system.md)).

**Rules**
- IDs must exist: SCR, FR, EC, operationIds, events and permissions. QA fails on any unknown ID.
- The roles on a screen must hold the permissions it shows. Sensitive actions show the approval step (`X-Approval-Token`, FR-IAM-007).
- Offline behaviour follows each operation's `x-offline`. An `online-only` action is disabled offline, with a reason shown.

## Prototypes
Open [prototypes/index.html](../prototypes/index.html) straight from disk (no server, no build, no network). From the launcher you can:
- choose a flow;
- switch EN / বাংলা;
- switch density (`admin`, `touch`, `kds`);
- turn on **annotations**, which show each screen's SCR, FRs and operationIds.

All data is synthetic ([mock-data.js](../prototypes/assets/mock-data.js)). Each screen is a `<section data-scr data-fr data-ops>` and must match its wireframe.

## Coverage (generated)
<!-- ux-coverage:start -->
R1 screens: 88 · wireframed: 88 · in a prototype: 43.

| App | R1 screens | Wireframed | In a prototype |
|---|---|---|---|
| PLT | 7 | 7 | 0 |
| ADM | 34 | 34 | 7 |
| POS | 21 | 21 | 13 |
| WTR | 10 | 10 | 10 |
| KDS | 3 | 3 | 3 |
| EXP | 2 | 2 | 2 |
| QR | 8 | 8 | 8 |
| EDG | 3 | 3 | 0 |
<!-- ux-coverage:end -->
