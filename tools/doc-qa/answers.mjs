// Stage 3 answers (CR-001, PO approval 2026-12-21). primary -> [answer, gate|null, docs]
export const DATE = "2026-12-21";
export const BY = "PO (user), on Claude's recommendation";
export const answers = {
  "Q-007": ["Tax profile \"Restaurant (standard)\" VAT 5%, effective-dated; seeded 15% profiles for 3★+ hotel/bar restaurants and catering; pilot must not be a 3★+ hotel or bar restaurant", "G-TAX", "bangladesh-context, FR-PRC-003"],
  "Q-112": ["SD component supported but off for the pilot profile", "G-TAX", "FR-PRC-003/004"],
  "Q-113": ["Order: line → item discounts → order discount → service charge on discounted subtotal → VAT on (subtotal + service charge) → cash rounding at payment; pilot service charge 0%", "G-TAX", "FR-PRC-004, ADR-009"],
  "Q-114": ["Default VAT-exclusive prices with a \"Prices exclude 5% VAT\" notice on every customer menu; inclusive mode available", "G-TAX", "FR-PRC-003, FR-QR"],
  "Q-115": ["Superset Mushak 6.3 template; reprints marked COPY/প্রতিলিপি; corrections by Mushak 6.7 credit note; no numbering reset by default", "G-TAX", "FR-BIL-005/006/008"],
  "Q-206": ["Same as Q-115: superset Mushak 6.3 and 6.7 credit-note templates; numbering per register series without reset by default (yearly reset on 1 July configurable)", "G-TAX", "FR-BIL-005/006"],
  "Q-116": ["Per-register invoice series <branch>-<register>-<seq>, issued at the paying register online or offline; final invoice always, no provisional numbers; fallback = edge agent single series", "G-TAX", "FR-BIL-005, BR-BIL-012, FR-SYN-006, ADR-007"],
  "Q-262": ["One invoice per check", "G-TAX", "FR-BIL-005, workflow 06"],
  "Q-155": ["Exact VAT and total on invoice; cash rounding is a separate line after the total, outside the VAT base", "G-TAX", "FR-PRC-011, FR-BIL-005"],
  "Q-008": ["EFD/SDC adapter interface in R1 (disabled), integration R2; FR-BIL-011 = P1; pilot not on a highway; existing EFD runs in parallel", "G-TAX", "FR-BIL-011, bangladesh-context"],
  "Q-118": ["No deletion of financial/audit records in R1; default retention ≥ 6 years; final period at G-TAX", "G-TAX", "NFR-AUD-001"],
  "Q-221": ["Gross/net sales definitions adopted; revenue on settlement business day; Mushak 9.1-ready monthly VAT summary", "G-ACCT", "FR-RPT, glossary"],
  "Q-350": ["AWS ap-southeast-1 (RDS PostgreSQL Multi-AZ, ElastiCache Valkey, ECS Fargate, S3); backups to ap-south-1; Cloudflare CDN; latency study before go-live", null, "ADR-015, deployment-and-infrastructure, tech-stack"],
  "Q-351": ["Cross-border hosting with R1 data minimization, classification tags, DPA and privacy notice; option D ready", "G-LEGAL", "ADR-015, NFR-PRIV-003, security-architecture"],
  "Q-103": ["Reference pilot profile: 1 branch, 25 tables, 3 stations, ~150 items, 20 staff, 2 POS, 4 waiter devices, 2 KDS, 3 printers, peak ~120 orders/h", "G-SITE", "scope-and-mvp"],
  "Q-180": ["Hardware matrix: Windows 10/11 touch AIO POS; Android 12+ waiter phones; Android 12+ KDS tablets/boxes; Chrome/Edge only; no Android POS with built-in printer in R1", "G-SITE", "integrations-and-hardware, NFR-COMP-001"],
  "Q-312": ["80 mm thermal ESC/POS LAN printers with GS v 0 raster; all Bangla rasterized by the edge agent; drawer via receipt printer", "G-SITE", "FR-INT-001/002, NFR-L10N-003"],
  "Q-353": ["Dedicated fanless mini-PC (Ubuntu Server LTS) appliance on UPS, platform-managed; flat staff subnet, no client isolation, isolated guest Wi-Fi", "G-SITE", "ADR-007, integrations-and-hardware"],
  "Q-003": ["Site prerequisite: network gear, edge agent, ≥ 1 POS and KOT printers on UPS ≥ 60 min", "G-SITE", "integrations-and-hardware"],
  "Q-109": ["Pilot discovery in weeks 1–2 after baseline approval (2-day on-site visit, baselines, site survey)", null, "roadmap-and-releases"],
  "Q-110": ["OSC-01..12 are the R1 UAT exit criteria", null, "operational-workflows, dor-dod, roadmap"],
  "Q-357": ["One origin per app with SW app-shell cache; devices reach agent via wss://<agent-id>.edge.<domain> with ACME DNS-01 public cert; LNA permission at pairing; LAN TLS mandatory", null, "ADR-006/007, NFR-SEC-007, security-architecture"],
  "Q-159": ["No native shell in R1; minimal device data, OS disk encryption, remote revoke/wipe, WebCrypto keys for sensitive fields", null, "FR-SYN-002, ADR-012"],
  "Q-201": ["No direct printing in R1; agent on UPS with watchdog and spare appliance", null, "FR-INT-001, FR-KIT, FR-SYN-013"],
  "Q-209": ["MFS_MANUAL allowed offline with TrxID; listed in \"Payments to verify\"", null, "FR-PAY-007, FR-SYN-007"],
  "Q-305": ["Device snapshot always wins on replay; PRICE_MISMATCH review case and recorded variance", null, "offline-and-sync, FR-SYN-008"],
  "Q-006": ["Yes: standalone bank terminal, POS records card type/last 4/approval code, reconciled at shift close", null, "FR-PAY-003, FR-CSH"],
  "Q-210": ["One drawer per cashier per shift; shared mode off; waiters do not take payment by default", null, "FR-CSH-001, FR-WTR-010, permissions-matrix"],
  "Q-227": ["Defaults: cashier discount ≤ 10%; waiter request-only; post-fire void/comp = manager; refunds manager, > ৳5,000 owner; paid-out ≤ ৳500; variance ≤ ±৳100", null, "permissions-matrix, FR-CSH, FR-PAY"],
  "Q-104": ["Self-approval allowed by default, audited and flagged self_approved, shown in exceptions report; SoD-1 optional", null, "stakeholders-and-roles, FR-IAM, FR-RPT"],
  "Q-107": ["POS takeaway fires on send; fire-on-payment default for kiosk/online (R2)", null, "channel-fulfillment-matrix, FR-POS, FR-ORD"],
  "Q-213": ["AUTO_OPEN; first QR round of every session needs staff acceptance; no session PIN by default", null, "FR-QR, FR-DIN, security-architecture"],
  "Q-403": ["Escalation 2 min waiter → 4 min supervisor/POS → 5 min guest message; configurable", null, "FR-QR-017, EC-029"],
  "Q-404": ["Day close needs every order settled, voided or carried over with reason; dine-in sessions past cutoff carry over; sync conflicts block close", "G-ACCT", "FR-CSH-008, BR-SYN-019, EC-019"],
  "Q-405": ["Price at each round's submission (line snapshot)", null, "FR-PRC-014, EC-012, ADR-009"],
  "Q-251": ["No fractional quantities in R1: item split = whole lines; amount split = split tender on one check", "G-TAX", "conceptual-erd, workflow 06, FR-BIL"],
  "Q-152": ["Yes: voiding an item that is FIRED but not started needs manager approval by default (`ordering.void_fired_requires_approval` = true, from the Q-227 limits); void before fire needs only a reason", null, "FR-CFG-008, permissions-matrix, FR-ORD"],
  "Q-160": ["No refunds offline; queued as requests", null, "FR-PAY-010, FR-POS-013"],
  "Q-228": ["Waiters request discounts only", null, "permissions-matrix, FR-WTR"],
  "Q-253": ["Remake/comp item at zero price with manager approval (FR-ORD-026); no recall after SERVED", null, "FR-ORD-026"],
  "Q-268": ["Training/sandbox mode required for R1 (FR-PLT-016)", null, "FR-PLT-016"],
  "Q-310": ["OWNER and ORG_ADMIN must use TOTP MFA with recovery codes from R1; other admin users may enrol; no SMS OTP fallback in R1 (R2 may add it)", null, "FR-IAM-009, BR-IAM-013, security-architecture", "CR-007"],
  "Q-313": ["No separate pilot stack: the pilot runs in the prod estate as an entitlement-gated pilot cohort", null, "infra/README §4, design-baseline §4", "APR-009"],
};
// risk re-scoring after decisions: id -> [L, I, mitigation suffix]
export const riskUpdates = {
  "R-250": ["L", "H", "Decided: per-register invoice series (Q-116); confirmation at G-TAX; fallback R-502"],
  "R-203": ["M", "H", "Decided defaults recorded (Q-007/113/115/116); EFD adapter slot; G-TAX before go-live"],
};
// risk status overrides (default Open)
export const riskStatus = {
  "R-405": "Closed — re-estimated in D-12 (APR-009)",
  "R-514": "Mitigated — cross-region backup replication approved (APR-009)",
  "R-511": "Mitigated — owner and org-admin MFA in R1 (CR-007)",
};
