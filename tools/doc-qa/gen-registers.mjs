// Generates open-questions.md and risk-register.md from fork-reports.md
import fs from "node:fs";
import { answers, riskUpdates, riskStatus, DATE, BY } from "./answers.mjs";
const [, , reportsPath, pmDir] = process.argv;
const src = fs.readFileSync(reportsPath, "utf8");

const qs = new Map(), rs = new Map();
let section = "";
for (const line of src.split(/\r?\n/)) {
  const h = line.match(/^## (.+)/); if (h) { section = h[1].replace(/\s*—.*$/, "").trim(); continue; }
  let m = line.match(/^(Q-\d{3}) \| (.+?) \| (.+?) \| (Y|N[^|]*) \| (.+)$/);
  if (m) { qs.set(m[1], { id: m[1], q: m[2], why: m[3], block: m[4].trim(), who: m[5].trim(), src: section }); continue; }
  m = line.match(/^(R-\d{3}) \| (.+?) \| (H|M|L) \| (H|M|L) \| (.+?) \| (.+)$/);
  if (m) rs.set(m[1], { id: m[1], risk: m[2], l: m[3], i: m[4], mit: m[5], owner: m[6].trim(), src: section });
}

// ---------- Topics ----------
const topics = [
  ["T1", "Tax, VAT & invoicing (Bangladesh)", "Q-007 Q-008 Q-111 Q-112 Q-113 Q-114 Q-115 Q-116 Q-117 Q-118 Q-153 Q-154 Q-155 Q-173 Q-204 Q-205 Q-206 Q-218 Q-261 Q-262 Q-267 Q-307 Q-317 Q-358 Q-359 Q-251 Q-221 Q-165"],
  ["T2", "Legal, privacy, hosting & commercial model", "Q-123 Q-177 Q-219 Q-309 Q-314 Q-351 Q-350 Q-120 Q-223"],
  ["T3", "Pilot profile, hardware & devices", "Q-002 Q-003 Q-004 Q-005 Q-103 Q-126 Q-161 Q-169 Q-180 Q-215 Q-304 Q-306 Q-312 Q-353 Q-356 Q-401 Q-214 Q-162 Q-102"],
  ["T4", "Offline operation, edge agent & LAN security", "Q-159 Q-160 Q-176 Q-201 Q-209 Q-266 Q-305 Q-308 Q-357"],
  ["T5", "Payments, cash, limits & approvals", "Q-006 Q-104 Q-105 Q-208 Q-210 Q-211 Q-227 Q-228 Q-265 Q-164 Q-264 Q-207 Q-318 Q-119 Q-402 Q-217 Q-260"],
  ["T6", "Ordering, dining & kitchen operating policies", "Q-107 Q-151 Q-152 Q-157 Q-158 Q-200 Q-203 Q-213 Q-216 Q-252 Q-253 Q-254 Q-255 Q-256 Q-257 Q-258 Q-263 Q-303 Q-403 Q-404 Q-405 Q-106 Q-259 Q-108"],
  ["T7", "Localization & UX", "Q-010 Q-122 Q-124 Q-163 Q-178 Q-179 Q-360 Q-100 Q-125 Q-127"],
  ["T8", "Integrations (R2+)", "Q-121 Q-150 Q-202 Q-222 Q-224 Q-225 Q-226 Q-311 Q-315 Q-316"],
  ["T9", "Product scope, platform & delivery", "Q-001 Q-009 Q-101 Q-109 Q-110 Q-156 Q-166 Q-167 Q-168 Q-170 Q-171 Q-172 Q-174 Q-175 Q-212 Q-220 Q-250 Q-268 Q-269 Q-300 Q-301 Q-302 Q-310 Q-313 Q-354 Q-406 Q-407 Q-352"],
];
// Duplicate clusters: primary -> members (answered together)
const clusters = [
  "Q-008 Q-117 Q-205 Q-317", "Q-116 Q-204 Q-267 Q-307 Q-358", "Q-113 Q-154 Q-261 Q-359", "Q-007 Q-111 Q-153",
  "Q-118 Q-173", "Q-351 Q-123 Q-314 Q-219 Q-177", "Q-120 Q-223", "Q-103 Q-002", "Q-180 Q-005 Q-126 Q-356 Q-215 Q-304",
  "Q-312 Q-004 Q-401 Q-169", "Q-353 Q-161 Q-306", "Q-357 Q-176 Q-308", "Q-201 Q-266", "Q-404 Q-254", "Q-403 Q-255",
  "Q-152 Q-263", "Q-213 Q-157", "Q-210 Q-105 Q-265", "Q-227 Q-208 Q-211 Q-164", "Q-318 Q-207", "Q-224 Q-150 Q-202 Q-315",
  "Q-316 Q-225", "Q-311 Q-121 Q-222", "Q-122 Q-163 Q-179", "Q-124 Q-360", "Q-167 Q-250", "Q-310 Q-171", "Q-301 Q-175",
].map((s) => s.split(" "));
const primaryOf = new Map();
for (const c of clusters) for (const id of c) primaryOf.set(id, c[0]);

const assigned = new Set();
const statusOf = (id) => {
  const a = answers[id]; if (a) return `**Answered** ${DATE}${a[1] ? ` · ${a[1]}` : ""}`;
  const p = primaryOf.get(id); if (p && p !== id && answers[p]) return `Answered → ${p}`;
  return "Open";
};
const blockingY = (q) => q.block.startsWith("Y");
const link = (id) => id;
let out = `# Open Questions & Decisions Register

> Status: Baseline v1.0 · Lifecycle stage: 3 — Approve (completed 2026-12-21, [APR-002](approval-log.md), [CR-001](change-control.md)) · Related: [risk-register](risk-register.md), [approval-log](approval-log.md), [scope-and-mvp](../01-overview/scope-and-mvp.md), [bangladesh-context](../03-business-domain/bangladesh-context.md)

Every **[Open]** item and most **[Assumption]** items in the documentation have a \`Q-nnn\` here. IDs were allocated in ranges per documentation area, so numbering is not contiguous. Several areas raised the **same underlying decision**; such questions are listed in a **decision cluster** with one *primary* ID. Answering the primary answers the whole cluster. IDs are never deleted: when answered, set **Status = Answered**, record the answer and the date, and raise a change request if an approved document changes ([change-control](change-control.md)).

**Blocking R1** = must be answered before Phase 2 detailed design of the affected area starts (stage 1 *Plan* of that work). Non-blocking items have a default **[Proposed]** answer in the referenced documents and can be confirmed later.

**Stage 3 outcome (2026-12-21):** all blocking R1 decisions were answered by the product owner (CR-001). Answers that still need an external authority carry a **go-live gate**: **G-TAX** (VAT consultant), **G-LEGAL** (legal counsel), **G-SITE** (site survey) or **G-ACCT** (accountant). The answer is the design basis now; the gate must be signed before R1 pilot go-live ([delivery-lifecycle](delivery-lifecycle.md)). If a gate contradicts an answer, the change goes through [change-control](change-control.md); the affected rules are configuration, not code.

`;
// Summary
const all = [...qs.values()];
const primaries = new Set(all.map((q) => primaryOf.get(q.id) || q.id));
const blockingPrim = [...primaries].filter((p) => { const ids = all.filter((q) => (primaryOf.get(q.id) || q.id) === p); return ids.some(blockingY); });
out += `## Summary\n\n| Metric | Count |\n|---|---|\n| Question IDs registered | ${all.length} |\n| Distinct decisions (after clustering duplicates) | ${primaries.size} |\n| Distinct decisions **blocking R1** | ${blockingPrim.length} |\n| Blocking R1 decisions answered | ${blockingPrim.filter((p) => answers[p]).length} |\n| Question IDs answered (incl. cluster members) | ${all.filter((q) => statusOf(q.id) !== "Open").length} |\n| Answers awaiting a go-live gate | ${Object.values(answers).filter((a) => a[1]).length} |\n\n`;
out += `### Blocking R1 decisions by original answerer\n\n| Primary Q | Decision | Answer from | Status |\n|---|---|---|---|\n`;
const ans = (p) => qs.get(p)?.who || "";
const order = (a, b) => ans(a).localeCompare(ans(b)) || a.localeCompare(b);
for (const p of blockingPrim.sort(order)) out += `| ${p} | ${qs.get(p)?.q ?? "?"} | ${ans(p)} | ${statusOf(p)} |\n`;

out += `\n### Decision clusters (duplicates answered together)\n\n| Primary | Also answers |\n|---|---|\n`;
for (const c of clusters) if (c.some((id) => qs.has(id))) out += `| ${c[0]} | ${c.slice(1).join(", ")} |\n`;

for (const [tid, title, ids] of topics) {
  const list = ids.split(" ").filter((id) => qs.has(id)).sort();
  out += `\n## ${tid}. ${title}\n\n| ID | Question | Why it matters | Blocking R1 | Answer from | Cluster | Raised in | Status |\n|---|---|---|---|---|---|---|---|\n`;
  for (const id of list) {
    assigned.add(id);
    const q = qs.get(id); const p = primaryOf.get(id);
    out += `| ${id} | ${q.q} | ${q.why} | ${q.block} | ${q.who} | ${p ? (p === id ? "**primary**" : `→ ${p}`) : "—"} | ${q.src} | ${statusOf(id)} |\n`;
  }
}
const left = all.filter((q) => !assigned.has(q.id));
if (left.length) {
  out += `\n## T10. Other\n\n| ID | Question | Why it matters | Blocking R1 | Answer from | Cluster | Raised in | Status |\n|---|---|---|---|---|---|---|---|\n`;
  for (const q of left) out += `| ${q.id} | ${q.q} | ${q.why} | ${q.block} | ${q.who} | — | ${q.src} | ${statusOf(q.id)} |\n`;
}
out += `\n## Answer log\n\n| Date | Q (primary) | Answer | Go-live gate | Answered by | Documents updated / CR |\n|---|---|---|---|---|---|\n`;
for (const [id, [a, g, d, ref]] of Object.entries(answers).sort()) out += `| ${DATE} | ${id} | ${a} | ${g || "—"} | ${BY} | ${d} · ${ref || "CR-001"} |\n`;
fs.writeFileSync(`${pmDir}/open-questions.md`, out);

// ---------- Risks ----------
const sc = { H: 3, M: 2, L: 1 };
const riskClusters = [
  ["Branch outages exceed offline design", "R-001 R-105 R-150 R-306 R-360"],
  ["Bangladesh tax/fiscal rules", "R-107 R-151 R-203 R-250 R-500 R-502 R-503"],
  ["Bangla printing on thermal printers", "R-106 R-153 R-200"],
  ["Pilot validation of assumptions", "R-101 R-103 R-104 R-102 R-506"],
  ["Hosting, latency & data residency", "R-307 R-354 R-355 R-361 R-501"],
  ["Branch LAN & browser constraints", "R-504 R-505"],
  ["Estimates & timeline", "R-403 R-405 R-300"],
];
const rc = new Map(); for (const [n, ids] of riskClusters) for (const id of ids.split(" ")) rc.set(id, n);
for (const [id, [l, i, m]] of Object.entries(riskUpdates)) { const r = rs.get(id); if (r) { r.l = l; r.i = i; r.mit = `${r.mit}. **${DATE}:** ${m}`; } }
const risks = [...rs.values()].map((r) => ({ ...r, score: sc[r.l] * sc[r.i] })).sort((a, b) => b.score - a.score || a.id.localeCompare(b.id));
const band = (s) => (s >= 6 ? "🔴 High" : s >= 3 ? "🟠 Medium" : "🟢 Low");
let rr = `# Risk Register

> Status: Baseline v1.0 · Lifecycle stage: 3 — Approve (reviewed 2026-12-21) · Related: [open-questions](open-questions.md), [roadmap-and-releases](roadmap-and-releases.md), [delivery-lifecycle](delivery-lifecycle.md), [change-control](change-control.md)

Risks and assumptions raised while preparing the baseline. **Score = Likelihood × Impact** (H=3, M=2, L=1): 6–9 High, 3–4 Medium, 1–2 Low. Risk IDs were allocated in ranges per documentation area (numbering not contiguous). Several entries describe the same underlying risk from different angles; they are grouped under a **theme** and should be managed together. Review this register at every lifecycle gate (stage 3 *Approve*, stage 8 *Verify*, stage 9 *Deploy*) and at least once per iteration.

## Summary

| Band | Count |
|---|---|
| 🔴 High (6–9) | ${risks.filter((r) => r.score >= 6).length} |
| 🟠 Medium (3–4) | ${risks.filter((r) => r.score >= 3 && r.score < 6).length} |
| 🟢 Low (1–2) | ${risks.filter((r) => r.score < 3).length} |
| **Total** | ${risks.length} |

## Risk themes

| Theme | Risk IDs | Highest score |
|---|---|---|
${riskClusters.map(([n, ids]) => { const l = ids.split(" ").filter((i) => rs.has(i)); return `| ${n} | ${l.join(", ")} | ${Math.max(...l.map((i) => risks.find((r) => r.id === i).score))} |`; }).join("\n")}

## Register (sorted by score)

| ID | Risk | L | I | Score | Band | Mitigation | Owner | Theme | Raised in | Status |
|---|---|---|---|---|---|---|---|---|---|---|
${risks.map((r) => `| ${r.id} | ${r.risk} | ${r.l} | ${r.i} | ${r.score} | ${band(r.score)} | ${r.mit} | ${r.owner} | ${rc.get(r.id) || "—"} | ${r.src} | ${riskStatus[r.id] || "Open"} |`).join("\n")}

## Review log

| Date | Reviewed by | Changes |
|---|---|---|
| 2026-12-21 | Documentation baseline (draft) | Register created from all documentation areas |
| 2026-12-21 | Stage 3 — Approve (CR-001) | Added R-500..R-506 from the stage 3 decisions; re-scored R-203 and R-250 after Q-007/Q-113/Q-115/Q-116 were decided |
`;
fs.writeFileSync(`${pmDir}/risk-register.md`, rr);
console.log(`questions: ${qs.size}, risks: ${rs.size}, unassigned questions: ${left.map((q) => q.id).join(",") || "none"}`);
