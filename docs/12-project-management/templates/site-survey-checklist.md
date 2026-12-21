# Template — Branch Site Survey & Hardware Checklist (G-SITE)

> Status: Baseline v1.3 · Lifecycle stage: 9 — Deploy (prerequisite) · Related: [delivery-lifecycle](../delivery-lifecycle.md) (go-live gate G-SITE), [integrations-and-hardware](../../07-architecture/integrations-and-hardware.md), [offline-and-sync](../../07-architecture/offline-and-sync.md), [ADR-007](../../11-adr/ADR-007-offline-edge-agent.md), [release-checklist](release-checklist.md)

Use this checklist once per branch, during pilot discovery ([Confirmed Q-109]) and again at installation. A branch goes live only when every **Required** line is ticked; the signed checklist is the evidence for **G-SITE** (APR-005 for the R1 pilot). Values come from the stage 3 decisions ([open-questions](../open-questions.md) answer log).

Tenant: ____ · Branch: ____ · Surveyed by: ____ · Date: YYYY-MM-DD · Client representative: ____

## A. Branch profile (compare with the reference pilot profile, [Confirmed Q-103])

| Item | Reference | Measured |
|---|---|---|
| Tables / seats | 25 tables | |
| Kitchen stations (incl. beverage, expo) | 3 | |
| Menu items (with modifiers) | ~150 | |
| Staff per shift / total | — / 20 | |
| POS registers · waiter devices · KDS · printers | 2 · 4 · 2 · 3 | |
| Payment mix (cash / MFS / card) | 60 / 25 / 15 % | |
| Peak orders per hour | ~120 | |
| Existing NBR EFD/SDC on site? ([Confirmed Q-008 · G-TAX], R-503) | No | |
| Highway location? 3★+ hotel or bar restaurant? (pilot selection criteria, Q-007/Q-008) | No / No | |

A material difference from the reference → raise a change request (R-506).

## B. Power ([Confirmed Q-003 · G-SITE])

| # | Check | Required | ✔ |
|---|---|---|---|
| B1 | Router, switch and staff access point on UPS ≥ 60 min | Yes | ☐ |
| B2 | Edge agent appliance on UPS ≥ 60 min | Yes | ☐ |
| B3 | At least one POS register and all KOT printers on UPS ≥ 60 min | Yes | ☐ |
| B4 | Generator/IPS changeover tested without device reboot | Recommended | ☐ |

## C. Network ([Confirmed Q-353 · G-SITE], [Confirmed Q-357])

| # | Check | Required | ✔ |
|---|---|---|---|
| C1 | One flat staff subnet for POS, waiter, KDS, printers and edge agent | Yes | ☐ |
| C2 | Client (AP) isolation **off** on the staff SSID | Yes | ☐ |
| C3 | Separate guest Wi-Fi, isolated from the staff subnet | Yes | ☐ |
| C3a | **Tested from guest Wi-Fi:** no staff host reachable; a raw print and a drawer-kick sequence to the printer address do nothing; the agent port is unreachable (NFR-SEC-007, TC-NFR-SEC-007-54; G-SITE condition, CR-007) | Yes | ☐ |
| C4 | DHCP reservations for the edge agent and every printer | Yes | ☐ |
| C5 | Router resolves `<agent-id>.edge.<platform-domain>` to the agent's LAN IP (no DNS-rebinding block); otherwise exception configured (R-504) | Yes | ☐ |
| C6 | Staff Wi-Fi coverage at every table, kitchen station and counter (signal ≥ −67 dBm) | Yes | ☐ |
| C7 | Primary internet + mobile-data backup router | Recommended | ☐ |

## D. Devices ([Confirmed Q-180 · G-SITE])

| # | Check | Required | ✔ |
|---|---|---|---|
| D1 | POS: Windows 10/11 touch all-in-one, current Chrome or Edge, BitLocker on ([Confirmed Q-159]) | Yes | ☐ |
| D2 | Waiter: Android 12+ phones, current Chrome, screen lock, disk encryption (default) | Yes | ☐ |
| D3 | KDS: Android 12+ tablet or display + Android box, Chrome kiosk mode, wall/stand mount away from heat | Yes | ☐ |
| D4 | Every device paired; Local Network Access permission granted and shown green in device health (R-505) | Yes | ☐ |
| D5 | Ops PWA installed from the cloud origin; offline start tested with the WAN unplugged | Yes | ☐ |

## E. Printing and cash drawer ([Confirmed Q-312 · G-SITE])

| # | Check | Required | ✔ |
|---|---|---|---|
| E1 | Printers are 80 mm thermal ESC/POS with Ethernet and `GS v 0` raster support (model on the certified list) | Yes | ☐ |
| E2 | Bangla receipt and KOT test print legible (raster via edge agent, NFR-L10N-003) | Yes | ☐ |
| E3 | Cash drawer opens via the receipt printer (RJ11 kick) | Yes | ☐ |
| E4 | Kitchen printers placed away from direct heat and grease | Recommended | ☐ |
| E5 | Each kitchen printer sustains 30 KOTs per minute and fire → printed KOT ≤ 5 s p95 at the expected peak (NFR-SCAL-002, NFR-PERF-003; CR-007) | Yes | ☐ |

## F. Edge agent appliance ([Confirmed Q-353 · G-SITE], [Confirmed Q-201])

| # | Check | Required | ✔ |
|---|---|---|---|
| F1 | Dedicated fanless mini-PC with the platform image (Ubuntu Server LTS), registered to the branch | Yes | ☐ |
| F2 | Agent certificate issued (ACME DNS-01) and devices connect over WSS | Yes | ☐ |
| F3 | Watchdog/auto-restart verified (kill the service → back within 30 s) | Yes | ☐ |
| F4 | Spare pre-imaged appliance available within the agreed swap time | Yes | ☐ |
| F5 | WAN-cut drill: order → KDS on LAN, KOT prints, cash payment, resync with no duplicates (ADR-007 fitness test) | Yes | ☐ |

## G. Sign-off

| Role | Name | Date | Signature |
|---|---|---|---|
| Tech lead | | | |
| Pilot client representative | | | |

Record the result as the G-SITE entry in the [approval-log](../approval-log.md).

## Change history

| Version | Date | Change | CR / APR |
|---|---|---|---|
| v1.3 | 2026-12-21 | CR-C36/C37 printer throughput and fire-to-print rows (E5); CR-C49 guest Wi-Fi isolation test (C3a) | CR-007 / APR-009 |
