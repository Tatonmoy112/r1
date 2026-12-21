# Hardware Lab — R1 Bill of Materials and Certification (D-10)

> Status: Draft v0.1 (Wave C, pending APR-009) · Lifecycle stage: 2 — Document (Phase 2) · Related: [integrations-and-hardware](../07-architecture/integrations-and-hardware.md), [offline-and-sync](../07-architecture/offline-and-sync.md), [test-strategy](../10-quality/test-strategy.md), [site-survey checklist](../12-project-management/templates/site-survey-checklist.md), [test cases](test-cases/README.md), [offline-sync-protocol](sync/offline-sync-protocol.md), [risk-register](../12-project-management/risk-register.md)

## 1. Purpose
The hardware lab is a physical copy of one pilot branch LAN. It has three uses:
1. **Certify** every device model before it goes on the supported hardware list ([integrations-and-hardware §6](../07-architecture/integrations-and-hardware.md)).
2. **Run the Hardware-level test cases** of D-08, together with the offline and LAN suites.
3. **Rehearse** the pilot installation, appliance swap and failure drills before go-live (G-SITE, APR-005).

The lab mirrors the **R1 supported hardware matrix** [Confirmed Q-180] and the **reference pilot profile** [Confirmed Q-103]: 1 branch, 25 tables, 3 stations, about 150 menu items, 2 POS registers, 4 waiter devices, 2 KDS, 3 printers (1 receipt, 2 KOT), peak about 120 orders per hour. If the site survey shows a different profile (R-506), the lab is adjusted through change control.

| Role | Supported in R1 | Browser / OS |
|---|---|---|
| POS | Windows 10/11 15.6" touch all-in-one, wired LAN, BitLocker on | Current Chrome or Edge, installed PWA |
| Waiter | Android 12+ phone, 6" or larger | Current Chrome, installed PWA (FR-WTR-012) |
| KDS | 10–13" Android 12+ tablet, or a 15–22" display with an Android box | Chrome in kiosk mode |
| Printers | 80 mm thermal ESC/POS, Ethernet (TCP 9100), `GS v 0` raster | — (Bangla always rasterised by the agent, NFR-L10N-003) |
| Edge agent | Dedicated fanless mini-PC, Ubuntu Server LTS, platform appliance | — |

## 2. Bill of materials
Prices are **indicative bands in BDT, [Estimate — get quotes]**. They are planning figures, not quotes. Buy from authorised Bangladesh distributors with a local warranty. Record the model, firmware and the date bought in the lab inventory.

| # | Item | Minimum specification | Candidate models (class) | Qty | Indicative band per unit (BDT) | Procurement notes |
|---|---|---|---|---|---|---|
| 1 | Receipt printer, tier 1 | 80 mm thermal, ESC/POS, Ethernet RJ45, auto-cutter, `GS v 0` raster, drawer port RJ11/RJ12 | Epson TM-T82III or TM-T20III class (LAN model) | 1 | 18,000–30,000 | Widely sold by local Epson distributors; confirm the **LAN** variant, not USB-only |
| 2 | Receipt / KOT printer, tier 2 | Same as #1 | Xprinter (e.g. XP-N160II LAN class) or Rongta (RP-class LAN) | 2 | 7,000–14,000 | Low-cost brands are common in Bangladesh restaurants. Raster quality and status reporting vary by firmware, so record the firmware |
| 3 | Cash drawer | 5 note / 8 coin, RJ11/RJ12 kick from the receipt printer, 12/24 V as the printer requires | Generic POS drawer (match the printer's kick voltage) | 1 | 4,000–8,000 | Check the cable pin-out against printer #1 and #2 |
| 4 | POS all-in-one | Windows 10/11 Pro, 15.6" capacitive touch, ≥ 4 GB RAM (8 GB recommended), SSD, wired LAN, TPM for BitLocker | Branded touch POS all-in-one (local or international brand) | 2 | 45,000–80,000 | Two units, to test two registers with their own invoice series (FR-BIL-005, BR-BIL-012) |
| 5 | Barcode scanner | USB HID keyboard wedge, 1D/2D | Any HID scanner (Honeywell, Zebra, or local-brand class) | 1 | 2,500–6,000 | No driver allowed: HID only (FR-INT-003) |
| 6 | Waiter phone | Android 12+, 6"+, ≥ 4 GB RAM, Wi-Fi 5 | Mid-range Android phones (two different brands, one at the minimum spec) | 2 | 12,000–22,000 | One at the minimum Android version, one current, so that NFR-COMP-001 covers the range |
| 7 | KDS tablet | Android 12+, 10–13", Wi-Fi 5, wall mount | Mid-range Android tablet | 1 | 15,000–32,000 | Add a heat- and grease-resistant case for the kitchen test |
| 8 | KDS large display set | 15–22" display + Android box (Android 12+), HDMI, Ethernet | Monitor + Android TV box class | 1 | 14,000–28,000 (set) | Kiosk-mode Chrome; check auto-start after a power loss |
| 9 | Edge agent appliance | Fanless mini-PC, x86-64, ≥ 8 GB RAM, ≥ 128 GB SSD, 1–2 GbE, TPM 2.0, Ubuntu Server LTS | Intel N100-class fanless mini-PC | 2 | 18,000–32,000 | One active and one **pre-imaged spare**, so the swap runbook can be rehearsed [Confirmed Q-353] |
| 10 | UPS | Line-interactive or online, ≥ 60 min for agent + router + switch + 1 receipt printer + 1 KOT printer [Confirmed Q-003] | 1–1.5 kVA class with an external battery if needed | 1 | 10,000–25,000 | Size from measured loads (§4.7); Bangladesh load-shedding makes the 60-minute rule critical |
| 11 | Router, consumer | Wi-Fi 5/6, **DNS-rebinding protection on by default** | A popular consumer router sold in Bangladesh | 1 | 3,000–8,000 | Reproduces R-504: proves the site-survey probe detects it and the DNS exception works |
| 12 | Router, business | Configurable DNS, DHCP reservations, VLAN/SSID isolation for guest Wi-Fi | Small-business router class | 1 | 6,000–15,000 | The recommended pilot setup [Confirmed Q-353] |
| 13 | Managed switch | 8-port gigabit, managed (port mirroring, port disable) | Small managed switch class | 1 | 3,500–8,000 | Port disable is used for fault injection (cut one device or printer) |
| 14 | Mobile-data failover | 4G router or hotspot + test SIM (data pack) | Any 4G LTE router / hotspot | 1 | 3,000–7,000 + data | Tests WAN failover and slow uplinks |
| 15 | Fault-injection host | Laptop or mini-PC with two NICs, running network emulation (latency, loss, WAN cut) between the router and the uplink | Re-use a team laptop + USB NIC | 1 | 0–3,000 (NIC) | Implements the "cloud cut" in §3 |
| 16 | Switched power strip | Remotely switchable outlets (or smart plugs) | Smart plug class | 2 | 1,500–3,000 | Repeatable power-loss tests for printers and the agent |
| 17 | Consumables | 80 mm thermal paper rolls (normal and low-quality), KOT paper, labels | — | 1 lot | 2,000–4,000 | Low-quality rolls are part of the readability test |

17 line items, 21 units in total, plus consumables. If the pilot already owns printers of other models (Q-312, found at the site survey), those models are validated in this lab before go-live.

## 3. Lab topology

```mermaid
flowchart LR
  subgraph WAN["Uplink"]
    isp["ISP uplink"]
    lte["4G failover router"]
  end
  fi["Fault-injection host: latency, loss, WAN cut"]
  subgraph LAN["Branch LAN (staff subnet, client isolation off)"]
    rt["Router: business or consumer with DNS-rebinding protection"]
    sw["Managed switch"]
    ag["Edge agent appliance (active)"]
    sp["Spare appliance (pre-imaged, powered off)"]
    pos1["POS 1: Windows AIO + drawer + scanner"]
    pos2["POS 2: Windows AIO"]
    p1["Receipt printer, tier 1 (Epson class)"]
    p2["KOT printer KITCHEN (tier 2)"]
    p3["KOT printer GRILL/BAR (tier 2)"]
    kds1["KDS tablet (Wi-Fi)"]
    kds2["KDS display + Android box (Ethernet)"]
    w1["Waiter phone A (Wi-Fi)"]
    w2["Waiter phone B (Wi-Fi)"]
  end
  ups["UPS: router, switch, agent, receipt + 1 KOT printer"]
  isp --> fi --> rt
  lte -.-> rt
  rt --- sw
  sw --- ag
  sw --- pos1
  sw --- pos2
  sw --- p1
  sw --- p2
  sw --- p3
  sw --- kds2
  rt -. "Wi-Fi" .- kds1
  rt -. "Wi-Fi" .- w1
  rt -. "Wi-Fi" .- w2
  ups -.-> rt
  ups -.-> sw
  ups -.-> ag
  ups -.-> p1
  ups -.-> p2
  sp -. "swap drill" .- sw
```

**Fault-injection scenarios.** Each one maps to a connectivity mode of the [offline-sync protocol](sync/offline-sync-protocol.md):

| Scenario | How | Expected mode |
|---|---|---|
| Cloud cut | Fault-injection host drops all WAN traffic | LAN_ONLY within 30 s (FR-SYN-002) |
| Slow / lossy uplink | 800 ms latency, 10 % loss | ONLINE with retries; no duplicates (NFR-REL-002) |
| Agent down | Power off the agent (switched strip) | Devices DEVICE_ONLY if the cloud is also cut; KDS falls back to the cloud if it is up (FR-KIT-015) |
| Device isolated | Disable the device's switch port or Wi-Fi | That device DEVICE_ONLY; others unaffected |
| Printer fault | Paper out, cover open, power off a printer | Job stays queued, POS alert, no lost or duplicate KOT (FR-SYN-005) |
| Branch power loss | Cut mains; UPS carries the core | Agent, router and printers on UPS keep working ≥ 60 min |
| WAN failover | Cut ISP with the 4G router connected | Back to ONLINE through 4G; sync resumes |

## 4. Certification procedures per device class
Each model runs its procedure. A model is added to the supported list only when every step passes, the result record (§5) is signed, and the setup guide exists (checklist item 10). The linked **Hardware-level TCs** (D-08) run on the same set-up and are recorded as test evidence.

### 4.1 Receipt and KOT printers
| Step | Procedure | Pass criteria |
|---|---|---|
| P1 | Print the agent test page and an admin test print for the printer (FR-ORG-007 pairing done, FR-INT-001) | Prints within 5 s; status ONLINE reported to the POS |
| P2 | ESC/POS basics: bold, double size, alignment, cut, logo raster | All render correctly; cut is clean |
| P3 | **Bangla raster:** 30-line EN + BN receipt, Mushak 6.3 invoice and a KOT with long Bangla names and conjuncts (ক্ষ, ঙ্গ, স্ক্র) | Legible on normal and low-quality paper; ≤ 2 s per 30-line receipt, p95 over 50 prints (NFR-L10N-003, R-106, R-153) |
| P4 | Paper out in the middle of a KOT, then refill | The full ticket prints again with a **REPRINT** marker, not counted as a manual reprint (EC-040, BR-SYN-008) |
| P5 | Cover open during a job; printer power cycle during a job | Correct status (cover open / offline) on the POS within 10 s; job resumes after recovery **without an agent restart**; no duplicate output (FR-SYN-005, FR-KIT-011) |
| P6 | Explicit reprint of a receipt and a KOT | Marked "REPRINT n", counted and audited (FR-BIL-009) |
| P7 | **Throughput:** 30 KOTs per minute for 10 minutes across both KOT printers, then the pilot peak profile (about 120 orders per hour, 2–3 KOTs per order) for 60 minutes | No lost or duplicate job; queue drains; p95 time from fire to printed ≤ 5 s at peak |
| P8 | Kitchen environment: KOT readability at arm's length after 4 h near the grill | Accepted by the pilot kitchen lead (checklist item 6) |

Linked TCs: TC-INT-001-01, TC-INT-001-02, TC-INT-001-03, TC-NFR-L10N-003-01, TC-CFG-009-01, TC-ORG-010-01, TC-KIT-006-01, TC-KIT-006-02, TC-KIT-006-04, TC-KIT-006-05, TC-KIT-006-08, TC-SYN-005-04, TC-TKW-002-02, TC-TKW-003-02, TC-TKW-004-03, TC-WTR-009-02.

### 4.2 Cash drawer
| Step | Procedure | Pass criteria |
|---|---|---|
| D1 | Cash payment on the POS | Drawer opens once (FR-INT-002) |
| D2 | No-sale open with and without permission | Opens only with permission; audited (FR-CSH-004) |
| D3 | Card or bKash payment, reprint, test page | Drawer does **not** open |
| D4 | Drawer cable unplugged or printer offline during a cash payment | Kick failure shown and audited; the payment stays recorded |

Linked TCs: TC-INT-002-01, TC-INT-002-02.

### 4.3 Barcode scanner
| Step | Procedure | Pass criteria |
|---|---|---|
| S1 | Scan known barcodes in POS order entry with focus on the search field, and with focus elsewhere | Item added; no stray characters in other fields (FR-INT-003, checklist item 9) |
| S2 | Scan an unknown barcode | "Not found" message; nothing added |

Linked TCs: TC-POS-001-05 (Hardware); TC-INT-003-01 and TC-INT-003-02 run in E2E on the same scanner.

### 4.4 POS all-in-one
| Step | Procedure | Pass criteria |
|---|---|---|
| A1 | Install the PWA in Chrome and Edge; pair the device | Installs; pairing code accepted within its 15-minute lifetime (FR-ORG-007) |
| A2 | Local Network Access (LNA) permission at pairing, then reset it in browser settings | Permission requested at pairing; after the reset the re-grant flow works and the health check shows the LNA state (R-505) |
| A3 | Reboot; check the local store | IndexedDB data persists after reboot (checklist item 7) |
| A4 | Tap latency during a 2-hour service simulation | ≤ 100 ms p95 (NFR-PERF-004) |
| A5 | BitLocker on; Windows update deferred outside trading hours | Confirmed in the device record |

Linked TCs: TC-NFR-COMP-001-01, TC-NFR-SEC-007-02.

### 4.5 Waiter phone
| Step | Procedure | Pass criteria |
|---|---|---|
| W1 | Install the PWA and pair | Works on both phones (FR-WTR-012) |
| W2 | 4-hour shift with the screen-wake lock and in-app alerts | Screen stays on; ready and service-request alerts arrive; battery ≥ 30 % left from a full charge |
| W3 | Walk the Wi-Fi coverage of the lab floor while ordering | No lost commands; queued orders replay on reconnect |

Linked TCs: TC-WTR-005-03, TC-WTR-012-01, TC-WTR-012-02.

### 4.6 KDS (tablet and display set)
| Step | Procedure | Pass criteria |
|---|---|---|
| K1 | Kiosk-mode Chrome, auto-start after a power loss | KDS back on the station queue within 2 min of power returning |
| K2 | Ticket latency online and LAN_ONLY | ≤ 2 s p95 online, ≤ 1 s p95 LAN_ONLY (NFR-PERF-003) |
| K3 | KDS app crash; agent down with the cloud up; both down | Queue reloads; falls back to KOT printing or the cloud as designed (FR-KIT-006, FR-KIT-015) |

Linked TCs: TC-KIT-006-06, TC-KIT-015-03, TC-KIT-015-04, TC-NFR-PERF-003-01.

### 4.7 Edge agent appliance, network and power
| Step | Procedure | Pass criteria |
|---|---|---|
| E1 | Provision from the appliance image; pair to the branch (FR-SYN-012) | Registers; the TLS key is generated on the agent and never leaves it (NFR-SEC-008); a publicly trusted certificate is issued for `<agent-id>.edge.<platform-domain>` |
| E2 | Plain HTTP or WS request to the agent | Refused; only WSS/HTTPS (NFR-SEC-007) |
| E3 | Certificate renewal: move the agent clock or use a short-lived staging certificate | Renews ≥ 14 days before expiry without dropping devices |
| E4 | Consumer router with DNS-rebinding protection | The site-survey probe detects it; the DNS exception or local override is documented and works (R-504) |
| E5 | Signed update applied with an empty outbox outside peak; a bad signature; a failing health check | Update applies; bad signature refused; failing update rolls back |
| E6 | **Spare swap:** power off the active appliance mid-service, install the pre-imaged spare, pair, resync | Service back within 30 min; invoice counters resume from max(cloud, agent, device) (FR-SYN-006) |
| E7 | UPS: cut mains with the planned load | Agent, router, switch, receipt and 1 KOT printer run ≥ 60 min [Confirmed Q-003]; measured load recorded |

Linked TCs: TC-SYN-012-01, TC-NFR-SEC-007-01, TC-NFR-SEC-007-02.

### 4.8 System soak (whole lab)
| Step | Procedure | Pass criteria |
|---|---|---|
| X1 | **8-hour LAN_ONLY soak** at the pilot peak profile, with ≥ 1,000 commands across 2 POS, 2 waiter phones and 2 KDS | 0 lost orders (NFR-REL-001), 0 duplicate financial transactions (NFR-REL-002), invoice series gap-free per register (BR-BIL-012), tap latency within NFR-PERF-004 (NFR-OFF-001) |
| X2 | Restore the WAN after X1 | 1,000+ commands sync in ≤ 5 min; conflicts go to the review queue (NFR-OFF-002, FR-SYN-009) |
| X3 | Agent and cloud both down for 15 min | DEVICE_ONLY within the guardrails; no printing; recovery without loss |

Linked TCs: TC-NFR-OFF-001-01, TC-NFR-OFF-002-01, TC-SYN-002-04.

## 5. Result record (one per model and firmware)

| Field | Value |
|---|---|
| Device class / model / firmware | |
| Serial number / date bought / supplier | |
| Lab build (app version, agent version, Chrome version) | |
| Steps run (§4 IDs) and result per step | Pass · Fail · N/A (reason) |
| Linked TCs run, with their result | |
| Measurements | e.g. print time p95, throughput, UPS minutes, battery left |
| Defects raised | Defect IDs |
| Setup guide and troubleshooting written | Link |
| Decision | Supported · Supported with limits (state them) · Not supported |
| Signed by (QA) / date | |
| Approved by (Tech lead) / date | |

## 6. Supported hardware list governance
- The **supported hardware list** lives with the integration docs and is maintained in stage 10 (Maintain).
- **Adding a model:**
  1. Someone proposes it: the support team, a client or the site survey.
  2. QA runs §4 for its class.
  3. The tech lead approves the result record.
  4. The model is added with its firmware and any limits.

  A firmware upgrade on a supported model needs a re-run of the class's steps P3–P5 (printers) or E1–E5 (agent).
- **Removing a model:** a model is removed when it is end-of-life, when a failure is found in the field, or when an OS or Chrome version stops being supported (NFR-COMP-001). Clients are told 30 days in advance.
- **Pilot-owned hardware** found at the site survey is certified before go-live (G-SITE). If it fails, the pilot buys a supported model (R-404).

## 7. Open items and CR candidates
- **Throughput target.** The checklist's 30 KOTs/min [Proposed] is well above the pilot peak (about 120 orders per hour) but below NFR-SCAL-002 (60 orders/min per branch). P7 tests both. If NFR-SCAL-002 is meant for kitchen printing too, a CR should state the per-printer target.
- **Fire-to-print target.** No NFR sets a target for the time from fire to printed KOT. This document proposes ≤ 5 s p95 at peak (P7) as a candidate addition to NFR-PERF-003.
- **Lab budget.** The sum of the bands in §2 is about BDT 2.5–5 lakh [Estimate — get quotes]. The product owner confirms it before purchase (R-404).
