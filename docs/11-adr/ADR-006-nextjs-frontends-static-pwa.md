# ADR-006 — Next.js for all frontends; ops & kiosk as static-export PWAs

> Status: Baseline v1.0 · Lifecycle stage: 2 — Document · Related: [ADR index](README.md) · [offline-and-sync](../07-architecture/offline-and-sync.md) · [tech-stack](../08-tech-stack/tech-stack.md)

| Field | Value |
|---|---|
| Status | **Accepted** (Baseline v1.0, 2026-12-21). The technical spike (see Verification) remains a stage-4 exit criterion; a failed spike triggers the option-B fallback through a superseding ADR. |
| Date | 2026-12-21 |
| Deciders | Product owner (APR-002), Tech lead, Frontend lead |

## Context
The reference project uses **Next.js 16.2.9 + React 19 + Tailwind v4**, and its AGENTS.md warns that Next 16 has breaking changes and that `node_modules/next/dist/docs/` must be read before coding [Verify]. We need four frontends with very different runtime needs:

| App | Users | Needs |
|---|---|---|
| admin | Owners, managers, platform staff | Auth-protected back office, data tables, reports. Online only. |
| storefront | Guests (QR) and online customers | SEO (FR-ONL-014), tenant routing by host (FR-CFG-012), fast first load on low-end phones (NFR-PERF-001, FR-QR-016) |
| ops | Cashier, waiter, kitchen, expo, order display | **Must work offline** (FR-POS-010, FR-WTR-011, FR-KIT-015), installable (FR-WTR-012), starts offline from its service-worker cache and talks to the edge agent on the LAN (FR-SYN-004) |
| kiosk | Walk-in customers | Locked-down full screen, fast, resettable (FR-KSK-008/009). Goes out of service when offline (FR-KSK-010). |

## Decision drivers
FR-SYN-001/004 · FR-WTR-012 · FR-ONL-014 · NFR-PERF-001 · NFR-COMP-001 · consistency with the reference ([ADR-014](ADR-014-design-system.md)).

## Considered options
| Option | Pros | Cons |
|---|---|---|
| **A. Next.js everywhere; admin + storefront SSR; ops + kiosk `output: 'export'` static PWAs** | One framework, router and build tool; reference components drop in; static bundle is CDN-hosted, precached by the service worker, and can also be kept by the edge agent as a recovery copy | Static export disables server features (middleware, server actions, route handlers, on-demand image optimisation) in ops/kiosk; service-worker tooling must be compatible with Next 16 |
| B. Next.js for admin/storefront, **Vite + React SPA** for ops/kiosk | Simplest offline SPA; mature PWA plugin | Two toolchains and routers; shared UI still works but config diverges |
| C. Native apps (React Native / Electron) for ops/kiosk | Deep device access | Second UI stack; heavier distribution and updates (see [tech-stack §4](../08-tech-stack/tech-stack.md)) |

## Decision
**A**, conditional on the spike. ops and kiosk are client-only apps built with static export. All data comes from the API or edge agent through `packages/api-client` and `packages/offline`. Routing uses client navigation only. A service worker precaches the app shell, fonts (Outfit + Bengali) and icons, and devices fetch the catalog into IndexedDB. **Fallback:** if the spike fails any exit criterion, ops/kiosk switch to option **B** without changing `packages/ui`, `domain` or `offline`. That change is recorded as a superseding ADR.

Specific rules:
- No Next server-only APIs in ops/kiosk (lint rule).
- **One origin per app** [Confirmed Q-357]. ops and kiosk always load from their cloud HTTPS origin, and the service worker caches the app shell, so an offline start uses the cache and **IndexedDB and the outbox stay in one origin** (a second origin would have its own, empty storage). The edge agent does not normally serve the bundle; its copy is a recovery path for re-provisioning a wiped device during an outage.
- Devices reach the agent from that origin over `wss://<agent-id>.edge.<platform-domain>`: a public DNS record points to the agent's LAN IP, and the cloud obtains a publicly trusted certificate via ACME DNS-01 and delivers it to the agent (no local CA). Device pairing grants Chrome's **Local Network Access** permission, which Chrome requires for public-origin requests (including WebSockets) to LAN addresses ([Chrome LNA guide](https://developer.chrome.com/docs/modern-web-guidance/guides/security/local-network-access)). TLS on the LAN is mandatory (NFR-SEC-007).
- Device auth uses device tokens in the `Authorization` header, not cookies ([ADR-012](ADR-012-authentication-devices-pin.md)), so cloud and agent accept the same credential.
- App versions follow NFR-UPG-002. The service worker prompts staff to reload at a safe moment (never mid-checkout).

## Consequences
- **Positive:** one framework, consistent DX, maximum reuse of reference components.
- **Negative:** some Next features are unused in two apps; image assets for ops/kiosk are pre-sized at upload.
- **Risks:** Next 16 static export or service-worker incompatibilities (R-351); router DNS-rebinding protection blocking the agent hostname (R-504, checked at the site survey); the Local Network Access permission being denied or reset on a device (R-505, re-granted at pairing; managed-device policy).

## Verification / fitness functions (spike exit criteria, stage 4 design phase)
1. ops builds with static export on the pinned Next 16.x, with no server features used. Verify against `node_modules/next/dist/docs/` [Verify].
2. The app installs as a PWA on the target Android tablet and Windows Chrome (NFR-COMP-001).
3. With the cloud unreachable, the app loads from the service-worker cache, reads the catalog from IndexedDB and submits orders to the edge agent (FR-SYN-002/004).
4. From the cloud origin, the installed app connects to the edge agent over `wss://<agent-id>.edge.<platform-domain>` with a valid certificate after the Local Network Access permission is granted; with the WAN cut, a cold start from the service-worker cache reaches the agent and replays the same-origin outbox.
5. next-intl EN/BN switching works client-side in the static build.
6. Lighthouse PWA and performance budgets: storefront meets NFR-PERF-001 on a throttled mid-range Android profile.

## Related
[ADR-005](ADR-005-monorepo-and-app-split.md) · [ADR-007](ADR-007-offline-edge-agent.md) · [ADR-014](ADR-014-design-system.md) · [app-and-screen-inventory](../09-ui-ux/app-and-screen-inventory.md)
